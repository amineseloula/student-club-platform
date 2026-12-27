-- D064. Preserve the existing releases and grant evidence. A 063 approval has
-- no reviewed generation and must be renewed before a pending job can run.
SET LOCAL search_path = pg_catalog;
ALTER TABLE ldc_content.content_release
    ADD COLUMN schedule_generation uuid,
    ADD COLUMN proposed_slug text CHECK (proposed_slug ~ '^[a-z0-9][a-z0-9-]{1,119}$');
ALTER TABLE ldc_content.release_schedule_approval
    ADD COLUMN schedule_generation uuid,
    ADD COLUMN reviewed_selection jsonb;

SET LOCAL ROLE ldc_content_owner;
UPDATE ldc_content.content_release SET schedule_generation = gen_random_uuid() WHERE stage = 'scheduled';
UPDATE ldc_content.release_schedule_approval a SET invalidated_at = clock_timestamp()
FROM ldc_content.content_release r WHERE r.content_release_id = a.content_release_id
    AND r.stage = 'scheduled' AND a.invalidated_at IS NULL;

-- Address history allows previously approved URLs to keep resolving to this item.
CREATE TABLE ldc_content_api.published_address (
    slug text PRIMARY KEY,
    item_id uuid NOT NULL,
    release_id uuid NOT NULL
);
INSERT INTO ldc_content_api.published_address
SELECT DISTINCT ON (i.slug) i.slug, i.content_item_id, r.content_release_id
FROM ldc_content.content_item i JOIN ldc_content.content_release r USING (content_item_id)
WHERE i.slug IS NOT NULL AND r.stage='published' AND r.archived_at IS NULL
ORDER BY i.slug, r.published_at DESC NULLS LAST, r.content_release_id;

CREATE FUNCTION ldc_content_api.check_address(item uuid, address text) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    IF address IS NULL THEN RETURN; END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('cms-address:'||address,0));
    IF EXISTS (SELECT FROM ldc_content.content_item WHERE slug=address AND content_item_id IS DISTINCT FROM item)
       OR EXISTS (SELECT FROM ldc_content_api.published_address WHERE slug=address AND item_id IS DISTINCT FROM item)
    THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
END $$;

CREATE FUNCTION ldc_content_api.content_by_address(address text,lang text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT ldc_content_api.public_content(coalesce((
        SELECT i.slug FROM ldc_content_api.published_address a JOIN ldc_content.content_item i
        ON i.content_item_id=a.item_id WHERE a.slug=address),address),lang)
$$;
GRANT EXECUTE ON FUNCTION ldc_content_api.content_by_address(text,text) TO ldc_app_runtime;

-- Release material is compared by immutable revision/asset IDs and the actual
-- mutable placement data. A schedule generation also changes on same-time retries
-- with a new command key, preventing an approval from an obsolete review screen.
CREATE FUNCTION ldc_content_api.selection(rel uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT jsonb_build_object(
        'item',i.content_item_id,'kind',i.content_kind,'address',coalesce(r.proposed_slug,i.slug),
        'base',r.base_release_id,'featured',r.featured,'visibility',r.visibility,
        'pins',(SELECT jsonb_agg(w.content_revision_id ORDER BY w.content_revision_id)
                FROM ldc_content.release_wording w WHERE w.content_release_id=rel),
        'related',(SELECT jsonb_agg(a.content_item_id ORDER BY a.content_item_id)
                   FROM ldc_content.release_related_article a WHERE a.content_release_id=rel),
        'embeds',(SELECT jsonb_agg(e.media_asset_id ORDER BY e.media_asset_id)
                  FROM ldc_content.release_embed e WHERE e.content_release_id=rel),
        'placements',(SELECT jsonb_agg(to_jsonb(p) ORDER BY p.display_order)
                      FROM ldc_content.album_placement p WHERE p.content_release_id=rel))
    FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
    WHERE r.content_release_id=rel
$$;

CREATE FUNCTION ldc_content_api.has_album_grant(person uuid,rel uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT EXISTS (SELECT FROM ldc_content.album_access_grant g
      WHERE g.content_release_id=rel AND g.person_id=person AND g.revoked_at IS NULL
        AND g.starts_at<=statement_timestamp() AND (g.ends_at IS NULL OR g.ends_at>statement_timestamp()))
$$;

-- Private originals remain in owner-specific workflows. A gallery never
-- confers private authority. Sharing needs a separately classified version.
CREATE FUNCTION ldc_content_api.shareable(classification text,visibility text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
    SELECT coalesce(classification='public' OR
        (classification='restricted' AND visibility IN ('restricted','members')),false)
$$;

CREATE FUNCTION ldc_content_api.check_candidate(rel uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE r ldc_content.content_release%ROWTYPE;
BEGIN
    SELECT * INTO STRICT r FROM ldc_content.content_release WHERE content_release_id=rel FOR UPDATE;
    IF r.base_release_id IS DISTINCT FROM (
        SELECT content_release_id FROM ldc_content.content_release
        WHERE content_item_id=r.content_item_id AND stage='published' AND archived_at IS NULL
        ORDER BY published_at DESC NULLS LAST,content_release_id DESC LIMIT 1)
    THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
    PERFORM ldc_content_api.check_address(r.content_item_id,r.proposed_slug);
    IF NOT EXISTS (SELECT FROM ldc_content.release_wording WHERE content_release_id=rel)
       OR EXISTS (
           SELECT FROM ldc_content.release_wording w JOIN ldc_content.content_revision v USING(content_revision_id)
           LEFT JOIN ldc_content.content_locale l USING(content_locale_id) WHERE w.content_release_id=rel
           GROUP BY l.content_item_id,l.language_code
           HAVING l.content_item_id IS DISTINCT FROM r.content_item_id OR count(*)>1
               OR l.language_code::text NOT IN ('en','fr','ar'))
       OR EXISTS (
           SELECT FROM (
               SELECT media_asset_id,'site_media' purpose FROM ldc_content.release_embed WHERE content_release_id=rel
               UNION ALL
               SELECT media_asset_id,'gallery_private' FROM ldc_content.album_placement WHERE content_release_id=rel
           ) u JOIN ldc_content.media_asset a USING(media_asset_id)
           WHERE a.purpose<>u.purpose OR NOT ldc_content_api.shareable(a.classification,r.visibility)
              OR (u.purpose='gallery_private' AND (a.media_kind<>'image' OR NOT EXISTS (
                   SELECT FROM ldc_content.content_item WHERE content_item_id=r.content_item_id AND content_kind='album')))
              OR NOT ldc_content_api.asset_is_usable(a.media_asset_id)
              OR NOT ldc_content_api.subject_consent_valid(a.media_asset_id,rel))
    THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
END $$;

-- Both the standalone worker and the interactive command call this function.
-- Keep 063's independent live authority, due-time, consent and audit checks.
ALTER FUNCTION ldc_content_api.publish_locked(uuid,uuid,uuid) RENAME TO publish_locked_063;
CREATE FUNCTION ldc_content_api.publish_locked(release_id uuid,publisher uuid,correlation uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE r ldc_content.content_release%ROWTYPE;
BEGIN
    SELECT * INTO STRICT r FROM ldc_content.content_release WHERE content_release_id=release_id FOR UPDATE;
    IF r.stage NOT IN ('scheduled','draft') THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
    IF r.stage='scheduled' AND NOT EXISTS (
        SELECT FROM ldc_content.release_schedule_approval a
        JOIN ldc_shared.historical_actor h ON h.historical_actor_id=a.approver_actor_id
        JOIN ldc_shared.historical_actor s ON s.historical_actor_id=r.publisher_actor_id
        WHERE a.content_release_id=release_id AND a.invalidated_at IS NULL
          AND a.schedule_generation=r.schedule_generation AND a.scheduled_for=r.scheduled_for
          AND a.reviewed_selection=ldc_content_api.selection(release_id)
          AND h.person_id<>s.person_id AND ldc_access.cms_can_publish(h.person_id,r.schedule_issuer))
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='schedule_approval_required'; END IF;
    PERFORM ldc_content_api.check_candidate(release_id);
    PERFORM ldc_content_api.publish_locked_063(release_id,publisher,correlation);
    IF r.proposed_slug IS NOT NULL THEN
        UPDATE ldc_content.content_item SET slug=r.proposed_slug,updated_at=clock_timestamp()
        WHERE content_item_id=r.content_item_id;
    END IF;
    INSERT INTO ldc_content_api.published_address(slug,item_id,release_id)
        SELECT slug,content_item_id,r.content_release_id FROM ldc_content.content_item
        WHERE content_item_id=r.content_item_id AND slug IS NOT NULL ON CONFLICT DO NOTHING;
END $$;
-- Retain the installed signed command and audit implementation as a private
-- delegate. Check receipts before state-dependent guards to preserve retries.
ALTER FUNCTION ldc_content_api.command(jsonb,text,jsonb,uuid) RENAME TO command_063;
REVOKE EXECUTE ON FUNCTION ldc_content_api.command_063(jsonb,text,jsonb,uuid) FROM ldc_app_runtime, PUBLIC;
CREATE FUNCTION ldc_content_api.command(p_identity jsonb,p_operation text,p_body jsonb,p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
<<review_command>>
DECLARE
    actor jsonb; person uuid; result jsonb; generation uuid;
    item uuid:=(p_body->>'content_item_id')::uuid;
    rel uuid:=(p_body->>'content_release_id')::uuid;
    key_id uuid:=(p_identity->>'request_key')::uuid;
    address text:=p_body->>'proposed_slug';
    r ldc_content.content_release%ROWTYPE;
BEGIN
    IF p_operation NOT IN ('content.schedule_release','content.approve_schedule','content.upsert_item',
        'content.create_release','content.preview_release','content.list_revisions') THEN
        RETURN ldc_content_api.command_063(p_identity,p_operation,p_body,p_correlation);
    END IF;
    actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
    person:=(actor->>'person_id')::uuid;
    IF NOT ldc_content_api.has_permission(actor,CASE WHEN p_operation IN
       ('content.schedule_release','content.approve_schedule') THEN 'content.publish' ELSE 'content.edit' END)
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    IF p_operation NOT IN ('content.preview_release','content.list_revisions') THEN
        result:=ldc_content_api.receipt_lookup(p_operation,person,key_id,p_body);
        IF result IS NOT NULL THEN RETURN result; END IF;
    END IF;
    IF rel IS NOT NULL THEN
        SELECT content_item_id INTO item FROM ldc_content.content_release WHERE content_release_id=rel;
        IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='not_found'; END IF;
    END IF;
    PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=item FOR UPDATE;
    IF rel IS NOT NULL THEN
        SELECT * INTO STRICT r FROM ldc_content.content_release WHERE content_release_id=rel FOR UPDATE;
    END IF;
    IF p_operation IN ('content.approve_schedule','content.preview_release','content.list_revisions')
        AND EXISTS (SELECT FROM ldc_content.content_release cr JOIN ldc_content.content_item i USING(content_item_id)
            WHERE cr.content_item_id=item AND i.content_kind='album' AND cr.visibility<>'public'
            AND (rel IS NULL OR cr.content_release_id=rel)
            AND NOT ldc_content_api.workspace_release(person,cr.content_release_id))
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    IF p_operation='content.upsert_item' THEN
        IF EXISTS (SELECT FROM ldc_content.content_item i WHERE i.content_item_id=item
            AND i.slug IS DISTINCT FROM p_body->>'slug' AND EXISTS (
                SELECT FROM ldc_content.content_release cr WHERE cr.content_item_id=item
                AND (cr.stage IN ('published','scheduled') OR cr.published_at IS NOT NULL)))
        THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
        PERFORM ldc_content_api.check_address(item,p_body->>'slug');
    ELSIF p_operation='content.create_release' THEN
        PERFORM ldc_content_api.check_address(item,address);
        IF EXISTS (SELECT FROM jsonb_array_elements_text(p_body->'embed_asset_ids') e(id)
          JOIN ldc_content.media_asset m ON m.media_asset_id=e.id::uuid
          WHERE NOT ldc_content_api.shareable(m.classification,coalesce(p_body->>'visibility','public')))
        THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
    ELSIF p_operation='content.schedule_release' THEN
        IF r.stage NOT IN ('draft','scheduled') OR p_body->>'scheduled_for' IS NULL
           OR NOT isfinite((p_body->>'scheduled_for')::timestamptz)
           OR (p_body->>'scheduled_for')::timestamptz<=clock_timestamp()
        THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
        PERFORM ldc_content_api.check_candidate(rel);
    ELSIF p_operation='content.approve_schedule' THEN
        IF r.stage<>'scheduled' OR r.schedule_generation IS NULL
           OR r.schedule_generation IS DISTINCT FROM (p_body->>'expected_generation')::uuid
        THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
        PERFORM ldc_content_api.check_candidate(rel);
    END IF;

    result:=ldc_content_api.command_063(p_identity,p_operation,p_body,p_correlation);
    IF p_operation='content.create_release' AND address IS NOT NULL THEN
        UPDATE ldc_content.content_release SET proposed_slug=address
        WHERE content_release_id=(result->>'content_release_id')::uuid;
    ELSIF p_operation='content.schedule_release' THEN
        generation:=gen_random_uuid();
        UPDATE ldc_content.content_release SET schedule_generation=generation WHERE content_release_id=rel;
        result:=result||jsonb_build_object('schedule_generation',generation);
        UPDATE ldc_content_api.write_result SET result=review_command.result
        WHERE receipt_id=ldc_service.completed_identity_request('cms.'||p_operation,person,key_id,p_body);
    ELSIF p_operation='content.approve_schedule' THEN
        UPDATE ldc_content.release_schedule_approval SET schedule_generation=r.schedule_generation,
            reviewed_selection=ldc_content_api.selection(rel)
        WHERE release_schedule_approval_id=(result->>'release_schedule_approval_id')::uuid;
    ELSIF p_operation='content.preview_release' THEN
        result:=result||jsonb_build_object('schedule_generation',r.schedule_generation,'proposed_slug',r.proposed_slug,
            'embed_asset_ids',(SELECT coalesce(jsonb_agg(e.media_asset_id ORDER BY e.media_asset_id),'[]')
                FROM ldc_content.release_embed e JOIN ldc_content.media_asset m USING(media_asset_id)
                WHERE e.content_release_id=rel AND ldc_content_api.shareable(m.classification,r.visibility)
                    AND ldc_content_api.asset_is_usable(m.media_asset_id)
                    AND ldc_content_api.subject_consent_valid(m.media_asset_id,rel)));
    END IF;
    RETURN result;
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.command(jsonb,text,jsonb,uuid) TO ldc_app_runtime;


-- Serialize a takedown against publication using the same item then release order.
-- An approved replacement is a different selection, even at the same due time.
ALTER FUNCTION ldc_content_api.apply_review(uuid,jsonb,uuid) RENAME TO apply_review_063;
CREATE FUNCTION ldc_content_api.apply_review(id uuid,b jsonb,reviewer uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE review ldc_content.publication_review%ROWTYPE; r ldc_content.content_release%ROWTYPE;
BEGIN
    SELECT * INTO review FROM ldc_content.publication_review WHERE publication_review_id=id;
    IF review.content_release_id IS NOT NULL THEN
        PERFORM 1 FROM ldc_content.content_item i JOIN ldc_content.content_release cr USING(content_item_id)
        WHERE cr.content_release_id=review.content_release_id FOR UPDATE OF i;
        SELECT * INTO r FROM ldc_content.content_release
        WHERE content_release_id=review.content_release_id FOR UPDATE;
        IF b->>'disposition'='replaced' AND (
            NOT EXISTS (SELECT FROM ldc_content.media_asset m WHERE m.media_asset_id=(b->>'replacement_asset_id')::uuid
                 AND ldc_content_api.shareable(m.classification,r.visibility))
            OR (review.affected_use='album' AND (
                ldc_content_api.album_wording(r.content_release_id,'en') IS NULL OR
                (r.visibility<>'public' AND NOT ldc_content_api.has_album_grant(
                    (SELECT person_id FROM ldc_shared.historical_actor WHERE historical_actor_id=reviewer),
                    r.content_release_id)))))
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    END IF;
    PERFORM ldc_content_api.apply_review_063(id,b,reviewer);
    IF r.stage='scheduled' AND b->>'disposition'='replaced' THEN
        UPDATE ldc_content.release_schedule_approval SET invalidated_at=clock_timestamp()
        WHERE content_release_id=r.content_release_id AND invalidated_at IS NULL;
        UPDATE ldc_content.content_release SET schedule_generation=gen_random_uuid()
        WHERE content_release_id=r.content_release_id;
    END IF;
END $$;

-- A deletion-only edit keeps placement identity, order, caption and cover of
-- every survivor. New material requires a draft release and publication.
CREATE FUNCTION ldc_content_api.remove_placements(rel uuid, requested jsonb, editor uuid)
RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    IF EXISTS (
        SELECT FROM jsonb_array_elements(requested) x
        LEFT JOIN ldc_content.album_placement p ON p.content_release_id=rel
          AND p.display_order=(x->>'display_order')::bigint
        WHERE p.album_placement_id IS NULL OR p.media_asset_id IS DISTINCT FROM (x->>'media_asset_id')::uuid
          OR p.caption IS DISTINCT FROM x->>'caption' OR p.captions IS DISTINCT FROM coalesce(x->'captions','{}'::jsonb)
          OR p.is_cover IS DISTINCT FROM coalesce((x->>'is_cover')::boolean,false))
        OR EXISTS (SELECT FROM jsonb_array_elements(requested) x GROUP BY x->>'display_order' HAVING count(*)>1)
    THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    WITH removed AS (
        DELETE FROM ldc_content.album_placement p WHERE p.content_release_id=rel AND NOT EXISTS (
            SELECT FROM jsonb_array_elements(requested) x WHERE (x->>'display_order')::bigint=p.display_order)
        RETURNING p.*
    )
    INSERT INTO ldc_content_api.placement_history SELECT removed.*,clock_timestamp(),editor FROM removed;
END $$;

ALTER FUNCTION ldc_content_api.media_command(jsonb,text,jsonb,uuid) RENAME TO media_command_063;
REVOKE EXECUTE ON FUNCTION ldc_content_api.media_command_063(jsonb,text,jsonb,uuid) FROM ldc_app_runtime, PUBLIC;
CREATE FUNCTION ldc_content_api.media_command(p_identity jsonb,p_operation text,p_body jsonb,p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    actor jsonb; person uuid; cached jsonb;
    rel uuid:=(p_body->>'content_release_id')::uuid;
    k uuid:=(p_identity->>'request_key')::uuid;
    r ldc_content.content_release%ROWTYPE;
BEGIN
    IF p_operation='consent.list_reviews' THEN
        actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
        IF NOT ldc_content_api.has_permission(actor,'consent.manage') THEN
            RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        RETURN ldc_content_api.review_list((actor->>'person_id')::uuid,p_body->>'disposition');
    END IF;
    IF p_operation='album.set_placements' THEN
        actor:=ldc_content_api.resolve_verified_actor(p_identity,p_operation);
        IF NOT ldc_content_api.has_permission(actor,'content.edit') THEN
            RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        person:=(actor->>'person_id')::uuid;
        cached:=ldc_content_api.receipt_lookup(p_operation,person,k,p_body);
        IF cached IS NOT NULL THEN RETURN cached; END IF;
        SELECT cr.* INTO r FROM ldc_content.content_release cr JOIN ldc_content.content_item i USING(content_item_id)
        WHERE cr.content_release_id=rel AND i.content_kind='album' FOR UPDATE OF cr;
        IF NOT FOUND OR ldc_content_api.album_wording(rel,'en') IS NULL OR jsonb_typeof(p_body->'placements') IS DISTINCT FROM 'array'
        THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
        IF r.stage='published' THEN
            PERFORM ldc_content_api.remove_placements(rel,p_body->'placements',
                ldc_content_api.ensure_historical_actor(person));
            PERFORM ldc_service.write_audit(person,'set_placements','content_release',rel,p_correlation,
                'removal_only','signed_content_command');
            RETURN ldc_content_api.receipt_save(p_operation,person,k,p_body,
                jsonb_build_object('content_release_id',rel,'updated',true));
        END IF;
        IF EXISTS (SELECT FROM jsonb_array_elements(p_body->'placements') x
            JOIN ldc_content.media_asset a ON a.media_asset_id=(x->>'media_asset_id')::uuid
            WHERE NOT ldc_content_api.shareable(a.classification,r.visibility))
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    END IF;
    RETURN ldc_content_api.media_command_063(p_identity,p_operation,p_body,p_correlation);
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.media_command(jsonb,text,jsonb,uuid) TO ldc_app_runtime;


CREATE OR REPLACE FUNCTION ldc_content_api.album_read(
    p_identity jsonb,
    p_release_id uuid,
    p_at timestamptz DEFAULT statement_timestamp()
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_rel ldc_content.content_release%ROWTYPE;
    v_actor jsonb;
    v_person_id uuid;
    v_items jsonb;
BEGIN
    p_at:=statement_timestamp();
    SELECT * INTO v_rel
    FROM ldc_content.content_release
    WHERE content_release_id = p_release_id
      AND EXISTS (SELECT FROM ldc_content.content_item ci WHERE ci.content_item_id=ldc_content.content_release.content_item_id AND ci.content_kind='album')
      AND stage = 'published'
      AND archived_at IS NULL
      AND (published_at IS NULL OR published_at <= p_at);

    IF NOT FOUND OR ldc_content_api.album_wording(p_release_id,'en') IS NULL THEN
        RETURN NULL;
    END IF;

    IF v_rel.visibility <> 'public' THEN
        v_actor := ldc_content_api.resolve_verified_actor(p_identity, 'album.read');
        v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
        IF NOT EXISTS (
               SELECT 1 FROM ldc_content.album_access_grant g
               WHERE g.content_release_id = v_rel.content_release_id
                 AND g.person_id = v_person_id
                 AND g.starts_at <= p_at
                 AND (g.ends_at IS NULL OR p_at < g.ends_at)
                 AND g.revoked_at IS NULL
           ) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    END IF;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'album_placement_id', ap.album_placement_id,
        'display_order', ap.display_order,
        'is_cover', ap.is_cover,
        'caption', ap.caption, 'captions',ap.captions,
        'media_asset_id', ma.media_asset_id,
        'media_kind', ma.media_kind,
        'mime_type', ma.mime_type
    ) ORDER BY ap.display_order), '[]'::jsonb)
    INTO v_items
    FROM ldc_content.album_placement ap
    JOIN ldc_content.media_asset ma ON ma.media_asset_id = ap.media_asset_id
    WHERE ap.content_release_id = v_rel.content_release_id
      AND ma.purpose='gallery_private' AND ma.media_kind='image'
      AND ldc_content_api.shareable(ma.classification,v_rel.visibility)
      AND ldc_content_api.asset_is_usable(ma.media_asset_id, p_at)
      AND ldc_content_api.subject_consent_valid(ma.media_asset_id, v_rel.content_release_id, p_at);

    RETURN jsonb_build_object(
        'content_release_id', v_rel.content_release_id,
        'content_item_id', v_rel.content_item_id,
        'visibility', v_rel.visibility,
        'items', v_items
    );
END;
$$;

CREATE OR REPLACE FUNCTION ldc_content_api.album_cover(rel uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT p.media_asset_id FROM ldc_content.album_placement p
    JOIN ldc_content.content_release r USING(content_release_id)
    JOIN ldc_content.media_asset a USING(media_asset_id)
    WHERE p.content_release_id=rel AND p.is_cover AND a.purpose='gallery_private' AND a.media_kind='image'
      AND ldc_content_api.shareable(a.classification,r.visibility)
      AND r.stage='published' AND r.archived_at IS NULL
      AND ldc_content_api.album_wording(rel,'en') IS NOT NULL
      AND ldc_content_api.asset_is_usable(p.media_asset_id)
      AND ldc_content_api.subject_consent_valid(p.media_asset_id, rel)
    ORDER BY p.display_order LIMIT 1
$$;

CREATE OR REPLACE FUNCTION ldc_content_api.asset_allowed(person uuid,asset uuid,requested text,rel uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT EXISTS (
        SELECT FROM ldc_content.media_asset m JOIN ldc_content_api.synthetic_object o ON o.asset_id=m.media_asset_id
        WHERE m.media_asset_id=asset AND m.purpose=requested AND ldc_content_api.asset_is_usable(asset)
          AND ldc_content_api.consent_for_use(asset,rel,statement_timestamp(),
              CASE WHEN requested='profile' THEN (SELECT p.visibility FROM ldc_content.profile_image_assignment p
                  WHERE p.person_id=person AND p.media_asset_id=asset AND p.ended_at IS NULL)
                  ELSE (SELECT r.visibility FROM ldc_content.content_release r WHERE r.content_release_id=rel) END)
          AND (requested='profile' AND rel IS NULL AND EXISTS (
              SELECT FROM ldc_content.profile_image_assignment a JOIN ldc_shared.historical_actor h
              ON h.historical_actor_id=m.supplier_actor_id WHERE a.media_asset_id=asset AND a.person_id=person
              AND h.person_id=person AND a.ended_at IS NULL)
          OR EXISTS (
              SELECT FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
              WHERE r.content_release_id=rel AND r.stage='published' AND r.archived_at IS NULL
                AND r.published_at<=statement_timestamp() AND (
                  requested='site_media' AND r.visibility='public' AND m.classification='public'
                  AND (ldc_content_api.public_content(i.slug,'en')->>'release_id')::uuid=rel
                  AND EXISTS (SELECT FROM ldc_content.release_embed e WHERE e.content_release_id=rel AND e.media_asset_id=asset)
                  OR requested='gallery_private' AND i.content_kind='album' AND m.media_kind='image'
                AND ldc_content_api.album_wording(rel,'en') IS NOT NULL
                AND ldc_content_api.shareable(m.classification,r.visibility)
                  AND EXISTS (SELECT FROM ldc_content.album_placement a WHERE a.content_release_id=rel AND a.media_asset_id=asset)
                  AND (r.visibility='public' AND m.classification='public' OR r.visibility<>'public' AND EXISTS (
                      SELECT FROM ldc_content.album_access_grant g WHERE g.content_release_id=rel AND g.person_id=person
                      AND g.revoked_at IS NULL AND g.starts_at<=statement_timestamp() AND (g.ends_at IS NULL OR g.ends_at>statement_timestamp())))
                )))
    )
$$;

CREATE OR REPLACE FUNCTION ldc_content_api.communication_asset_ok(asset uuid,is_public boolean) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT NOT EXISTS (SELECT FROM ldc_content.media_asset m
        WHERE m.media_asset_id=asset AND m.classification='private')
    AND ldc_content_api.consent_for_use(asset,NULL,statement_timestamp(),CASE WHEN is_public THEN 'public' ELSE 'restricted' END)
        AND NOT EXISTS(SELECT FROM ldc_content_api.synthetic_object WHERE asset_id=asset AND NOT ldc_content_api.asset_is_usable(asset))
        AND NOT EXISTS(SELECT FROM ldc_content.publication_review WHERE reviewed_asset_id=asset
            AND affected_use='announcement' AND use_visibility=CASE WHEN is_public THEN 'public' ELSE 'restricted' END AND disposition IN ('pending','removed','replaced'))
$$;

CREATE FUNCTION ldc_content_api.workspace_release(person uuid,rel uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT EXISTS (SELECT FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
        WHERE r.content_release_id=rel AND (i.content_kind<>'album' OR
            (ldc_content_api.album_wording(rel,'en') IS NOT NULL AND
             (r.visibility='public' OR ldc_content_api.has_album_grant(person,rel)
                OR (r.stage='draft' AND EXISTS (SELECT FROM ldc_shared.historical_actor h
                    WHERE h.historical_actor_id=r.publisher_actor_id AND h.person_id=person))))))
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
      'items',coalesce((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.slug) FROM ldc_content.content_item i WHERE editor
            AND (i.content_kind<>'album' OR NOT EXISTS (
                SELECT FROM ldc_content.content_release r WHERE r.content_item_id=i.content_item_id
                AND r.visibility<>'public'
                AND NOT ldc_content_api.workspace_release(person,r.content_release_id)))),'[]'),
      'releases',coalesce((SELECT jsonb_agg(jsonb_build_object('id',content_release_id,'item',content_item_id,
        'stage',stage,'schedule_generation',schedule_generation,'proposed_slug',proposed_slug,
        'scheduled_for',scheduled_for,'failure_reason',failure_reason) ORDER BY content_release_id)
        FROM ldc_content.content_release r WHERE editor AND ldc_content_api.workspace_release(person,r.content_release_id)),'[]'),
      'assets',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_asset_id,'purpose',purpose,
        'scan',scan_status,'clearance',clearance,'deleted',soft_deleted_at IS NOT NULL) ORDER BY submitted_at DESC)
        FROM ldc_content.media_asset m
            WHERE (media OR consent OR editor AND purpose IN ('gallery_private','site_media'))
            AND (m.classification<>'private' OR media OR EXISTS (
                SELECT FROM ldc_shared.historical_actor h WHERE h.historical_actor_id=m.supplier_actor_id AND h.person_id=person))
            AND (m.purpose<>'gallery_private' OR (
                NOT EXISTS (SELECT FROM ldc_content.album_placement p WHERE p.media_asset_id=m.media_asset_id
                    AND NOT ldc_content_api.workspace_release(person,p.content_release_id))
                AND (m.classification='public' OR media OR EXISTS (
                    SELECT FROM ldc_shared.historical_actor h WHERE h.historical_actor_id=m.supplier_actor_id AND h.person_id=person)
                    OR EXISTS (SELECT FROM ldc_content.album_placement p WHERE p.media_asset_id=m.media_asset_id
                        AND ldc_content_api.has_album_grant(person,p.content_release_id)))))),'[]'),
      'subjects',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_subject_id,'name',protected_designation)) FROM ldc_content.media_subject WHERE consent),'[]'),
      'consents',coalesce((SELECT jsonb_agg(jsonb_build_object('id',consent_grant_id,'subject',media_subject_id,'purpose',authorized_purpose))
           FROM ldc_content.consent_grant WHERE consent),'[]'),
      'placements',coalesce((SELECT jsonb_agg(jsonb_build_object('release',p.content_release_id,'media_asset_id',p.media_asset_id,
        'display_order',p.display_order,'caption',p.caption,'captions',p.captions,'is_cover',p.is_cover) ORDER BY p.display_order)
        FROM ldc_content.album_placement p
            JOIN ldc_content.content_release r USING(content_release_id)
            JOIN ldc_content.media_asset m USING(media_asset_id)
            WHERE editor AND ldc_content_api.workspace_release(person,p.content_release_id)
            AND ldc_content_api.shareable(m.classification,r.visibility)
            AND ldc_content_api.asset_is_usable(m.media_asset_id)
            AND ldc_content_api.subject_consent_valid(m.media_asset_id,p.content_release_id)),'[]'),
      'album_grants',coalesce((SELECT jsonb_agg(jsonb_build_object('id',g.album_access_grant_id,'release',g.content_release_id,'person',g.person_id))
        FROM ldc_content.album_access_grant g WHERE editor AND g.revoked_at IS NULL AND ldc_content_api.workspace_release(person,g.content_release_id)),'[]'),
      'sponsorships',coalesce((SELECT jsonb_agg(to_jsonb(s)) FROM ldc_content.sponsorship s WHERE editor),'[]'),
      'partners',coalesce((SELECT jsonb_agg(jsonb_build_object('id',partner_id,'name',recognized_name,'description',relationship_description,'standing',partner_standing,'starts_on',starts_on,'ends_on',ends_on))
        FROM ldc_content.partner WHERE editor),'[]'));
END $$;

-- Finance retains exclusive ownership of its documents. Shared exposes only
-- parent IDs to the D review writer, with no ledger or reader data.
RESET ROLE;
GRANT SELECT(supporting_document_id) ON ldc_finance.supporting_document TO ldc_service_owner;
SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.cms_proof_uses(asset uuid) RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT supporting_document_id FROM ldc_finance.supporting_document WHERE media_asset_id=asset
$$;
REVOKE ALL ON FUNCTION ldc_service.cms_proof_uses(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.cms_proof_uses(uuid) TO ldc_content_owner;
RESET ROLE;
SET LOCAL ROLE ldc_content_owner;

-- A reviewer may see an opaque task without authority over its parent. Only
-- disclose album metadata for an explicitly authorized, resolved release.
CREATE FUNCTION ldc_content_api.review_list(person uuid,filter_by text) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'publication_review_id',pr.publication_review_id,
        'opened_at',pr.opened_at,'affected_use',pr.affected_use,
        'disposition',pr.disposition,'action_time',pr.action_time,
        'consent_withdrawal_id',pr.consent_withdrawal_id,
        'parent_visible',access.allowed,
        'parent_use_id',CASE WHEN access.allowed THEN pr.parent_use_id END,
        'content_release_id',CASE WHEN access.allowed THEN pr.content_release_id END,
        'reviewed_asset_id',CASE WHEN access.allowed THEN pr.reviewed_asset_id END,
        'replacement_asset_id',CASE WHEN access.allowed THEN pr.replacement_asset_id END,
        'residual_exposure',CASE WHEN access.allowed THEN pr.residual_exposure END,
        'parent_slug',CASE WHEN access.allowed THEN i.slug END,
        'visibility',CASE WHEN access.allowed THEN pr.use_visibility END
    ) ORDER BY pr.opened_at DESC,pr.publication_review_id),'[]'::jsonb)
    FROM ldc_content.publication_review pr
    LEFT JOIN ldc_content.content_release r USING(content_release_id)
    LEFT JOIN ldc_content.content_item i USING(content_item_id)
    CROSS JOIN LATERAL (SELECT coalesce(CASE
        WHEN pr.affected_use IN ('profile','finance_proof') THEN false
        WHEN pr.affected_use='announcement' THEN pr.use_visibility='public'
        WHEN i.content_kind='album' THEN ldc_content_api.album_wording(pr.content_release_id,'en') IS NOT NULL
            AND (r.visibility='public' OR ldc_content_api.has_album_grant(person,pr.content_release_id))
        WHEN pr.content_release_id IS NOT NULL THEN r.visibility='public'
        ELSE pr.affected_use IN ('depiction','derivative') END,false) AS allowed) access
    WHERE filter_by IS NULL OR filter_by=pr.disposition
$$;


CREATE OR REPLACE FUNCTION ldc_content_api.open_withdrawal_reviews(grant_id uuid,withdrawal uuid,instant timestamptz) RETURNS void
LANGUAGE sql SET search_path=pg_catalog AS $$
    WITH RECURSIVE family(id,original) AS (
      SELECT d.media_asset_id,d.media_asset_id FROM ldc_content.depiction d JOIN ldc_content.consent_grant g USING(media_subject_id)
      WHERE g.consent_grant_id=grant_id
      UNION SELECT m.media_asset_id,f.original FROM family f JOIN ldc_content.media_asset m ON m.source_asset_id=f.id
    ), uses AS (
      SELECT f.*,u.* FROM family f CROSS JOIN LATERAL (
          SELECT 'album' kind,a.album_placement_id parent,a.content_release_id rel FROM ldc_content.album_placement a WHERE a.media_asset_id=f.id
          UNION ALL SELECT 'historical_placement',h.album_placement_id,h.content_release_id FROM ldc_content_api.placement_history h WHERE h.media_asset_id=f.id
          UNION ALL SELECT 'embed',e.content_release_id,e.content_release_id FROM ldc_content.release_embed e WHERE e.media_asset_id=f.id
          UNION ALL SELECT 'historical_embed',review.content_release_id,review.content_release_id
            FROM ldc_content.publication_review review WHERE review.reviewed_asset_id=f.id
            AND review.affected_use='embed' AND review.disposition='replaced'
          UNION ALL SELECT 'finance_proof',document,NULL FROM ldc_service.cms_proof_uses(f.id) document
        UNION ALL SELECT 'announcement',edition,NULL FROM ldc_service.cms_attachment_uses(f.id) edition
          UNION ALL SELECT 'profile',p.profile_image_assignment_id,NULL FROM ldc_content.profile_image_assignment p WHERE p.media_asset_id=f.id
          UNION ALL SELECT 'derivative',f.id,NULL WHERE f.id<>f.original
      ) u
    ), affected AS (
      SELECT * FROM uses UNION ALL SELECT id,original,'depiction',id,NULL FROM family f WHERE NOT EXISTS(SELECT FROM uses u WHERE u.id=f.id)
    )
    INSERT INTO ldc_content.publication_review(publication_review_id,opened_at,affected_use,disposition,
        consent_withdrawal_id,reviewed_asset_id,content_release_id,parent_use_id,use_visibility)
    SELECT gen_random_uuid(),instant,t.kind,'pending',withdrawal,t.id,t.rel,t.parent,scope.visibility
    FROM (SELECT DISTINCT kind,parent,rel,id,original FROM affected) t
    JOIN ldc_content.media_asset a ON a.media_asset_id=t.id
    JOIN ldc_content.consent_grant g ON g.consent_grant_id=grant_id
    JOIN ldc_content.consent_withdrawal w ON w.consent_withdrawal_id=withdrawal
    LEFT JOIN ldc_content.content_release r ON r.content_release_id=t.rel
    CROSS JOIN LATERAL (SELECT CASE WHEN t.kind='announcement' THEN ldc_service.cms_attachment_visibility(t.parent)
        WHEN t.kind='finance_proof' THEN a.classification
        WHEN t.kind='profile' THEN (SELECT p.visibility FROM ldc_content.profile_image_assignment p WHERE p.profile_image_assignment_id=t.parent)
        ELSE r.visibility END AS visibility) scope
    WHERE a.purpose=g.authorized_purpose AND (g.publication_scope IS NULL OR g.publication_scope IN ('all',scope.visibility,t.rel::text))
      AND w.affected_scope IN ('all',g.authorized_purpose,t.id::text,t.original::text,t.rel::text,scope.visibility)
      AND (EXISTS(SELECT FROM ldc_content.consent_asset_scope s WHERE s.consent_grant_id=grant_id AND s.media_asset_id IN (t.original,t.id))
        OR EXISTS(SELECT FROM ldc_content.consent_release_scope s WHERE s.consent_grant_id=grant_id AND s.content_release_id=t.rel))
$$;

-- Keyset paging. The public cursor contains the publication instant and
-- release ID. Recover the leading featured flag from that same visible row,
-- never from an untrusted query parameter. Include a UUID tie-breaker.
CREATE FUNCTION ldc_content_api.catalog_rows(kind text)
RETURNS TABLE(id uuid, moment timestamptz, priority boolean, address text, album boolean)
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT current_release.content_release_id,coalesce(current_release.published_at,i.created_at),
           current_release.featured,i.slug,i.content_kind='album'
    FROM ldc_content.content_item i
    CROSS JOIN LATERAL (
        SELECT r.* FROM ldc_content.content_release r WHERE r.content_item_id=i.content_item_id
        AND r.stage='published' AND r.archived_at IS NULL AND r.visibility='public'
        AND (r.published_at IS NULL OR r.published_at<=statement_timestamp())
        ORDER BY r.published_at DESC NULLS LAST,r.content_release_id DESC LIMIT 1
    ) current_release
    WHERE (kind=i.content_kind OR (kind='journal' AND i.content_kind IN ('article','news')))
      AND (i.slug IS NOT NULL OR i.content_kind='album')
      AND (i.content_kind<>'partner_presentation' OR EXISTS (
           SELECT FROM ldc_content.partner p WHERE p.partner_id=i.partner_id AND p.partner_standing='active'
           AND (p.starts_on IS NULL OR p.starts_on<=current_date) AND (p.ends_on IS NULL OR p.ends_on>=current_date)))
      AND EXISTS (
          SELECT FROM ldc_content.release_wording w JOIN ldc_content.content_revision v USING(content_revision_id)
          JOIN ldc_content.content_locale l USING(content_locale_id)
          WHERE w.content_release_id=current_release.content_release_id
            AND l.content_item_id=i.content_item_id AND l.language_code::text IN ('en','fr','ar'))
$$;

CREATE FUNCTION ldc_content_api.catalog_page(kind text,lang text,cursor_time timestamptz,cursor_id uuid,page_size integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE cursor_featured boolean;
BEGIN
    IF page_size IS NULL OR page_size NOT BETWEEN 1 AND 100 OR (cursor_time IS NULL)<>(cursor_id IS NULL)
       OR kind NOT IN ('journal','article','news','album','section','partner_presentation','faq')
       OR lang NOT IN ('en','fr','ar') THEN RETURN NULL; END IF;
    IF cursor_id IS NOT NULL THEN
        SELECT priority INTO cursor_featured FROM ldc_content_api.catalog_rows(kind)
        WHERE id=cursor_id AND moment=cursor_time;
        IF NOT FOUND THEN RETURN NULL; END IF;
    END IF;
    RETURN (
        WITH window_rows AS MATERIALIZED (
            SELECT * FROM ldc_content_api.catalog_rows(kind)
            WHERE cursor_id IS NULL OR (priority,moment,id)<(cursor_featured,cursor_time,cursor_id)
            ORDER BY priority DESC,moment DESC,id DESC LIMIT page_size+1
        ), shown AS (
            SELECT * FROM window_rows ORDER BY priority DESC,moment DESC,id DESC LIMIT page_size
        ), boundary AS (
            SELECT * FROM shown ORDER BY priority,moment,id LIMIT 1
        )
        SELECT jsonb_build_object('items',coalesce(jsonb_agg(
            CASE WHEN album THEN
                coalesce(ldc_content_api.public_content(address,lang),ldc_content_api.album_wording(id,lang))
                ||jsonb_build_object('cover_asset_id',ldc_content_api.album_cover(id))
            ELSE ldc_content_api.public_content(address,lang) END
            ORDER BY priority DESC,moment DESC,id DESC),'[]'::jsonb))
            || CASE WHEN (SELECT count(*) FROM window_rows)>page_size
                THEN (SELECT jsonb_build_object('next_before',moment,'next_id',id) FROM boundary)
                ELSE '{}'::jsonb END
        FROM shown
    );
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.catalog_page(text,text,timestamptz,uuid,integer) TO ldc_app_runtime;
-- The authenticated album index still calls the internal album-only projection.
REVOKE EXECUTE ON FUNCTION ldc_content_api.public_catalog(text,text) FROM ldc_app_runtime;
CREATE OR REPLACE FUNCTION ldc_content_api.public_catalog(kind text,lang text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_content_api.album_wording(id,lang) ||
        jsonb_build_object('cover_asset_id',ldc_content_api.album_cover(id))
        ORDER BY priority DESC,moment DESC,id DESC),'[]')
    FROM ldc_content_api.catalog_rows(kind) WHERE album
$$;

RESET ROLE;
