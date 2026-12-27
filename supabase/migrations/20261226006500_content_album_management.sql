-- D065. A workspace can be a strict subset of an album. Never infer deletes
-- from absence in it. No placement, history, review or grant is backfilled.
SET LOCAL search_path = pg_catalog;
ALTER TABLE ldc_content.content_release ADD COLUMN placement_version uuid NOT NULL DEFAULT gen_random_uuid();

SET LOCAL ROLE ldc_content_owner;
DROP FUNCTION ldc_content_api.remove_placements(uuid,jsonb,uuid);

-- A replacement retains its placement ID. Invalidate the previously read
-- version on withholding and adjudication as well as on explicit saves.
CREATE FUNCTION ldc_content_api.album_review_version() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    UPDATE ldc_content.content_release SET placement_version=gen_random_uuid()
    WHERE content_release_id=NEW.content_release_id;
    RETURN NEW;
END $$;
RESET ROLE;
CREATE TRIGGER album_review_version AFTER INSERT OR UPDATE OF disposition ON ldc_content.publication_review
    FOR EACH ROW WHEN (NEW.affected_use='album') EXECUTE FUNCTION ldc_content_api.album_review_version();

SET LOCAL ROLE ldc_content_owner;
-- Enumerate current vs historical uses only after a racing placement edit
-- has committed. Lock in a consistent order for a subject in several albums.
ALTER FUNCTION ldc_content_api.open_withdrawal_reviews(uuid,uuid,timestamptz) RENAME TO open_withdrawal_reviews_064;
CREATE FUNCTION ldc_content_api.open_withdrawal_reviews(grant_id uuid,withdrawal uuid,instant timestamptz)
RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    PERFORM 1 FROM ldc_content.content_release r WHERE r.content_release_id IN (
        WITH RECURSIVE family(id) AS (
            SELECT d.media_asset_id FROM ldc_content.depiction d JOIN ldc_content.consent_grant g USING(media_subject_id)
            WHERE g.consent_grant_id=grant_id
            UNION SELECT m.media_asset_id FROM ldc_content.media_asset m JOIN family f ON m.source_asset_id=f.id
        )
        SELECT p.content_release_id FROM ldc_content.album_placement p JOIN family f ON f.id=p.media_asset_id
    ) ORDER BY r.content_release_id FOR UPDATE;
    PERFORM ldc_content_api.open_withdrawal_reviews_064(grant_id,withdrawal,instant);
END $$;

CREATE FUNCTION ldc_content_api.visible_photo(rel uuid,asset uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT EXISTS (SELECT FROM ldc_content.content_release r CROSS JOIN ldc_content.media_asset m
        WHERE r.content_release_id=rel AND m.media_asset_id=asset
        AND m.purpose='gallery_private' AND m.media_kind='image'
        AND ldc_content_api.shareable(m.classification,r.visibility)
        AND ldc_content_api.asset_is_usable(asset)
        AND ldc_content_api.subject_consent_valid(asset,rel))
$$;

-- Item context only. Each release, grant, caption and photo still requires
-- its own permission. An item without a first release remains editable.
CREATE FUNCTION ldc_content_api.album_context(person uuid,item uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT NOT EXISTS (SELECT FROM ldc_content.content_release r WHERE r.content_item_id=item)
        OR EXISTS (SELECT FROM ldc_content.content_release r WHERE r.content_item_id=item
                   AND ldc_content_api.workspace_release(person,r.content_release_id))
$$;

CREATE OR REPLACE FUNCTION ldc_content_api.workspace(actor jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog AS $$
DECLARE editor boolean:=ldc_content_api.has_permission(actor,'content.edit') OR ldc_content_api.has_permission(actor,'content.publish');
 media boolean:=ldc_content_api.has_permission(actor,'media.manage');
 consent boolean:=ldc_content_api.has_permission(actor,'consent.manage');
    person uuid:=(actor->>'person_id')::uuid;
BEGIN
    IF NOT(editor OR media OR consent) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    RETURN jsonb_build_object(
      'items',coalesce((SELECT jsonb_agg(CASE WHEN i.content_kind='album' THEN jsonb_build_object(
          'content_item_id',i.content_item_id,'slug',i.slug,'content_kind',i.content_kind,'event_id',i.event_id)
          ELSE to_jsonb(i) END ORDER BY i.slug) FROM ldc_content.content_item i WHERE editor
          AND (i.content_kind<>'album' OR ldc_content_api.album_context(person,i.content_item_id))),'[]'),
      'releases',coalesce((SELECT jsonb_agg(jsonb_build_object('id',content_release_id,'item',content_item_id,
        'stage',stage,'schedule_generation',schedule_generation,'proposed_slug',proposed_slug,
        'scheduled_for',scheduled_for,'failure_reason',failure_reason)
        || CASE WHEN EXISTS (SELECT FROM ldc_content.content_item i WHERE i.content_item_id=r.content_item_id
                AND i.content_kind='album') THEN jsonb_build_object('placement_version',placement_version)
           ELSE '{}'::jsonb END ORDER BY content_release_id)
        FROM ldc_content.content_release r WHERE editor AND ldc_content_api.workspace_release(person,r.content_release_id)),'[]'),
      'assets',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_asset_id,'purpose',purpose,
        'scan',scan_status,'clearance',clearance,'deleted',soft_deleted_at IS NOT NULL) ORDER BY submitted_at DESC)
        FROM ldc_content.media_asset m
            WHERE (media OR consent OR editor AND purpose IN ('gallery_private','site_media'))
            AND (m.classification<>'private' OR media OR EXISTS (
                SELECT FROM ldc_shared.historical_actor h WHERE h.historical_actor_id=m.supplier_actor_id AND h.person_id=person))
            AND (m.purpose<>'gallery_private' OR (
                NOT EXISTS (SELECT FROM ldc_content.album_placement p WHERE p.media_asset_id=m.media_asset_id
                    AND (NOT ldc_content_api.workspace_release(person,p.content_release_id)
                        OR NOT ldc_content_api.visible_photo(p.content_release_id,p.media_asset_id)))
                AND (m.classification='public' OR media OR EXISTS (
                    SELECT FROM ldc_shared.historical_actor h WHERE h.historical_actor_id=m.supplier_actor_id AND h.person_id=person)
                    OR EXISTS (SELECT FROM ldc_content.album_placement p WHERE p.media_asset_id=m.media_asset_id
                        AND ldc_content_api.has_album_grant(person,p.content_release_id)))))),'[]'),
      'subjects',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_subject_id,'name',protected_designation)) FROM ldc_content.media_subject WHERE consent),'[]'),
      'consents',coalesce((SELECT jsonb_agg(jsonb_build_object('id',consent_grant_id,'subject',media_subject_id,'purpose',authorized_purpose))
           FROM ldc_content.consent_grant WHERE consent),'[]'),
      'placements',coalesce((SELECT jsonb_agg(jsonb_build_object('album_placement_id',p.album_placement_id,
        'release',p.content_release_id,'media_asset_id',p.media_asset_id,
        'display_order',p.display_order,'caption',p.caption,'captions',p.captions,'is_cover',p.is_cover) ORDER BY p.display_order)
        FROM ldc_content.album_placement p
            WHERE editor AND ldc_content_api.workspace_release(person,p.content_release_id)
            AND ldc_content_api.visible_photo(p.content_release_id,p.media_asset_id)),'[]'),
      'album_grants',coalesce((SELECT jsonb_agg(jsonb_build_object('id',g.album_access_grant_id,'release',g.content_release_id,'person',g.person_id))
        FROM ldc_content.album_access_grant g WHERE editor AND g.revoked_at IS NULL AND ldc_content_api.workspace_release(person,g.content_release_id)),'[]'),
      'sponsorships',coalesce((SELECT jsonb_agg(to_jsonb(s)) FROM ldc_content.sponsorship s WHERE editor),'[]'),
      'partners',coalesce((SELECT jsonb_agg(jsonb_build_object('id',partner_id,'name',recognized_name,'description',relationship_description,'standing',partner_standing,'starts_on',starts_on,'ends_on',ends_on))
        FROM ldc_content.partner WHERE editor),'[]'));
END $$;

-- Never include an ungranted pin or a link to a hidden source in history.
CREATE FUNCTION ldc_content_api.album_revision(person uuid,rev uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT CASE WHEN EXISTS (SELECT FROM ldc_content.release_wording WHERE content_revision_id=rev)
        THEN EXISTS (SELECT FROM ldc_content.release_wording w WHERE w.content_revision_id=rev
                     AND ldc_content_api.workspace_release(person,w.content_release_id))
        ELSE EXISTS (SELECT FROM ldc_content.content_revision v JOIN ldc_shared.historical_actor h
                     ON h.historical_actor_id=v.editor_actor_id
                     WHERE v.content_revision_id=rev AND h.person_id=person) END
$$;

-- Keep 064 publication, scheduling and preview checks. Guard item operations
-- too, including restoration by revision ID and inherited translations.
ALTER FUNCTION ldc_content_api.command(jsonb,text,jsonb,uuid) RENAME TO command_064;
REVOKE EXECUTE ON FUNCTION ldc_content_api.command_064(jsonb,text,jsonb,uuid) FROM PUBLIC,ldc_app_runtime;
CREATE FUNCTION ldc_content_api.command(p_identity jsonb,p_operation text,p_body jsonb,p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    actor jsonb; person uuid; item uuid; source_id uuid; result jsonb;
BEGIN
    IF p_operation NOT IN ('content.list_revisions','content.restore_revision','content.add_revision',
            'content.create_release','content.upsert_item') THEN
        RETURN ldc_content_api.command_064(p_identity,p_operation,p_body,p_correlation);
    END IF;
    actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
    IF NOT ldc_content_api.has_permission(actor,'content.edit') THEN
        RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    person:=(actor->>'person_id')::uuid;
    IF p_operation='content.restore_revision' THEN
        source_id:=(p_body->>'source_revision_id')::uuid;
        SELECT l.content_item_id INTO item FROM ldc_content.content_revision v
            JOIN ldc_content.content_locale l USING(content_locale_id) WHERE v.content_revision_id=source_id;
    ELSE
        item:=(p_body->>'content_item_id')::uuid;
    END IF;
    PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=item AND content_kind='album' FOR UPDATE;
    IF NOT FOUND THEN
        RETURN ldc_content_api.command_064(p_identity,p_operation,p_body,p_correlation);
    END IF;
    IF NOT ldc_content_api.album_context(person,item)
        OR (source_id IS NOT NULL AND NOT ldc_content_api.album_revision(person,source_id))
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    IF p_operation='content.list_revisions' THEN
        result:=ldc_content_api.command_063(p_identity,p_operation,p_body,p_correlation);
        RETURN (SELECT coalesce(jsonb_agg(CASE
            WHEN ldc_content_api.album_revision(person,(row_data->>'restored_from_revision_id')::uuid)
            THEN row_data ELSE row_data - 'restored_from_revision_id' END ORDER BY pos),'[]')
            FROM jsonb_array_elements(result) WITH ORDINALITY AS x(row_data,pos)
            WHERE ldc_content_api.album_revision(person,(row_data->>'content_revision_id')::uuid));
    END IF;
    IF p_operation='content.create_release' AND (
        EXISTS (SELECT FROM jsonb_array_elements_text(p_body->'revision_ids') x(id)
            WHERE NOT ldc_content_api.album_revision(person,id::uuid))
        OR EXISTS (SELECT FROM ldc_content.content_release r WHERE r.content_item_id=item
            AND r.stage='published' AND NOT ldc_content_api.workspace_release(person,r.content_release_id)))
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    RETURN ldc_content_api.command_064(p_identity,p_operation,p_body,p_correlation);
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.command(jsonb,text,jsonb,uuid) TO ldc_app_runtime;

-- All album writes serialize with publication and review (item, release,
-- placements). Re-read access under the same lock as grant revocation.
CREATE OR REPLACE FUNCTION ldc_content_api.media_command(p_identity jsonb,p_operation text,p_body jsonb,p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    actor jsonb; person uuid; cached jsonb;
    rel uuid:=(p_body->>'content_release_id')::uuid;
    k uuid:=(p_identity->>'request_key')::uuid;
    r ldc_content.content_release%ROWTYPE;
    ids uuid[]; editor uuid;
BEGIN
    IF p_operation='consent.list_reviews' THEN
        actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
        IF NOT ldc_content_api.has_permission(actor,'consent.manage') THEN
            RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        RETURN ldc_content_api.review_list((actor->>'person_id')::uuid,p_body->>'disposition');
    END IF;
    IF p_operation NOT IN ('album.set_placements','album.grant_access','album.revoke_access') THEN
        RETURN ldc_content_api.media_command_063(p_identity,p_operation,p_body,p_correlation);
    END IF;
    actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
    IF NOT ldc_content_api.has_permission(actor,'content.edit') THEN
        RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    person:=(actor->>'person_id')::uuid;
    IF p_operation='album.revoke_access' THEN
        SELECT content_release_id INTO rel FROM ldc_content.album_access_grant
        WHERE album_access_grant_id=(p_body->>'album_access_grant_id')::uuid;
    END IF;
    PERFORM 1 FROM ldc_content.content_item i JOIN ldc_content.content_release cr USING(content_item_id)
        WHERE cr.content_release_id=rel AND i.content_kind='album' FOR UPDATE OF i;
    IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
    SELECT * INTO STRICT r FROM ldc_content.content_release WHERE content_release_id=rel FOR UPDATE;
    IF ldc_content_api.album_wording(rel,'en') IS NULL THEN
        RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
    IF NOT ldc_content_api.workspace_release(person,rel)
        OR (r.visibility<>'public' AND r.stage<>'draft' AND NOT EXISTS (
            SELECT FROM ldc_content.album_access_grant g WHERE g.content_release_id=rel AND g.person_id=person
            AND g.revoked_at IS NULL AND g.starts_at<=clock_timestamp()
            AND (g.ends_at IS NULL OR g.ends_at>clock_timestamp()))) THEN
        RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    IF p_operation<>'album.set_placements' THEN
        RETURN ldc_content_api.media_command_063(p_identity,p_operation,p_body,p_correlation);
    END IF;
    cached:=ldc_content_api.receipt_lookup(p_operation,person,k,p_body);
    IF cached IS NOT NULL THEN RETURN cached; END IF;
    PERFORM 1 FROM ldc_content.album_placement WHERE content_release_id=rel
        ORDER BY album_placement_id FOR UPDATE;
    IF r.stage='published' THEN
        -- Reject even an empty legacy list. Neither mixed nor partial payloads
        -- can be interpreted as permission to remove a hidden sibling.
        IF p_body - ARRAY['content_release_id','expected_version','remove_placement_ids'] <> '{}'
            OR jsonb_typeof(p_body->'remove_placement_ids') IS DISTINCT FROM 'array'
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        IF (p_body->>'expected_version')::uuid IS DISTINCT FROM r.placement_version THEN
            RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
        ids:=ARRAY(SELECT id::uuid FROM jsonb_array_elements_text(p_body->'remove_placement_ids') x(id));
        IF cardinality(ids) NOT BETWEEN 1 AND 100 OR cardinality(ids)<>(SELECT count(DISTINCT id) FROM unnest(ids) x(id))
        THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
        IF cardinality(ids)<>(SELECT count(*) FROM ldc_content.album_placement p
            WHERE p.content_release_id=rel AND p.album_placement_id=ANY(ids)
            AND ldc_content_api.visible_photo(rel,p.media_asset_id))
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        editor:=ldc_content_api.ensure_historical_actor(person);
        WITH removed AS (
            DELETE FROM ldc_content.album_placement p
            WHERE p.content_release_id=rel AND p.album_placement_id=ANY(ids) RETURNING p.*
        )
        INSERT INTO ldc_content_api.placement_history SELECT removed.*,clock_timestamp(),editor FROM removed;
        PERFORM ldc_service.write_audit(person,'set_placements','content_release',rel,p_correlation,
            'removal_only','signed_content_command');
        cached:=ldc_content_api.receipt_save(p_operation,person,k,p_body,
            jsonb_build_object('content_release_id',rel,'updated',true));
    ELSE
        IF r.stage<>'draft' OR jsonb_typeof(p_body->'placements') IS DISTINCT FROM 'array'
            OR p_body - ARRAY['content_release_id','expected_version','placements'] <> '{}'
        THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
        -- A legacy first fill can initialize an untouched draft. Subsequent
        -- full edits require its version and a complete, visible draft.
        IF ((p_body ? 'expected_version' OR EXISTS (
                SELECT FROM ldc_content.album_placement WHERE content_release_id=rel) OR EXISTS (
                SELECT FROM ldc_content_api.placement_history WHERE content_release_id=rel))
            AND (p_body->>'expected_version')::uuid IS DISTINCT FROM r.placement_version)
            OR EXISTS (SELECT FROM ldc_content.album_placement p WHERE p.content_release_id=rel
                AND NOT ldc_content_api.visible_photo(rel,p.media_asset_id))
        THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
        IF EXISTS (SELECT FROM jsonb_array_elements(p_body->'placements') x
            JOIN ldc_content.media_asset a ON a.media_asset_id=(x->>'media_asset_id')::uuid
            WHERE NOT ldc_content_api.shareable(a.classification,r.visibility))
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        cached:=ldc_content_api.media_command_063(p_identity,p_operation,p_body,p_correlation);
    END IF;
    UPDATE ldc_content.content_release SET placement_version=gen_random_uuid() WHERE content_release_id=rel;
    RETURN cached;
END $$;
RESET ROLE;
