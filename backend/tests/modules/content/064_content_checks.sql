DO $$
BEGIN
    IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
        OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>'' THEN RAISE EXCEPTION 'Only disposable clusters'; END IF;
END $$;
CREATE FUNCTION public.d3_observe(asset uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
 SELECT jsonb_build_object(
 'object',exists(select from ldc_content_api.synthetic_object where asset_id=asset),
 'purged',(select purged_at from ldc_content.media_asset where media_asset_id=asset),
 'applied',(select count(*) from ldc_shared.privacy_disposition where affected_scope=asset::text and applied_at is not null),
 'state',(select state from ldc_content_api.cleanup_request where asset_id=asset),
 'active',(select count(*) from ldc_content.profile_image_assignment where media_asset_id=asset and ended_at is null),
 'ended',(select count(*) from ldc_content.profile_image_assignment where media_asset_id=asset and ended_at is not null),
 'linked',(select count(*) from ldc_content.profile_image_assignment where media_asset_id=asset and replacement_of_id is not null),
 'approvals',(select count(*) from ldc_content.release_schedule_approval where content_release_id=asset and invalidated_at is null))
$$;
REVOKE ALL ON FUNCTION public.d3_observe(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.d3_observe(uuid) TO ldc_fixture_test;
DO $$
DECLARE a uuid:='00000000-0000-4000-8000-000000077711'; b uuid:='00000000-0000-4000-8000-000000077712';
sample bytea:=decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC','base64');
BEGIN
IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
 OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>'' THEN RAISE EXCEPTION 'Only disposable cluster'; END IF;
INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,clearance,approval_standing,submitted_at,mime_type,object_version_ref,source_asset_id)
SELECT id,'site_media','image',length(sample),'public','quarantined','pending',now(),'image/png','synthetic:'||id,source FROM (VALUES(a,NULL::uuid),(b,a)) v(id,source);
INSERT INTO ldc_content_api.synthetic_object VALUES(a,sample,'image/png'),(b,sample,'image/png');
END $$;

-- Check preservation across an actual populated 063 boundary.
DO $$
DECLARE
    album uuid:='00000000-0000-4000-8000-000000077701';
    revision uuid:='00000000-0000-4000-8000-000000077702';
    rel uuid:='00000000-0000-4000-8000-000000077703';
    photo uuid:='00000000-0000-4000-8000-000000077704';
BEGIN
    IF EXISTS (SELECT FROM ldc_content.content_item WHERE slug='upgrade-existing') AND (
        ldc_content_api.content_by_address('upgrade-existing','en')->>'title' IS DISTINCT FROM 'Before correction'
        OR NOT EXISTS (SELECT FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
          JOIN ldc_content.release_schedule_approval a USING(content_release_id) WHERE i.slug='upgrade-existing'
            AND r.stage='scheduled' AND r.schedule_generation IS NOT NULL AND a.invalidated_at IS NOT NULL
            AND a.reviewed_selection IS NULL AND a.schedule_generation IS NULL))
    THEN RAISE EXCEPTION '063 published evidence lost or unversioned approval trusted'; END IF;
    IF NOT EXISTS (SELECT FROM ldc_content.content_item WHERE content_item_id=album) THEN
        IF EXISTS (SELECT FROM ldc_content.content_item WHERE content_item_id='00000000-0000-4000-8000-000000066001')
        THEN RAISE EXCEPTION '056 historical album missing'; END IF;
        -- Clean and 063 installations model exactly the post-060 unresolved state.
        INSERT INTO ldc_content.content_item(content_item_id,content_kind,created_at) VALUES(album,'album',now());
        INSERT INTO ldc_content.content_revision(content_revision_id,recorded_at,localized_version_id,title,
            original_locale_reference,editor_actor_id)
        VALUES(revision,now(),gen_random_uuid(),'Unresolved legacy album',revision,
            (SELECT historical_actor_id FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1));
        INSERT INTO ldc_content.content_release(content_release_id,content_item_id,stage,visibility,featured,published_at)
        VALUES(rel,album,'published','public',false,now());
        INSERT INTO ldc_content.release_wording VALUES(rel,revision);
    END IF;
    IF NOT EXISTS (SELECT FROM ldc_content.content_revision WHERE content_revision_id=revision
       AND original_locale_reference=revision AND content_locale_id IS NULL AND version_number IS NULL)
    THEN RAISE EXCEPTION 'Lost historical album evidence'; END IF;

    -- Simulate a previously cleared placement whose sole pin needs adjudication.
    INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,
        clearance,approval_standing,submitted_at,mime_type,object_version_ref,scan_status)
    SELECT photo,'gallery_private','image',length(payload),'public','cleared','approved',now(),'image/png',
        'synthetic:'||photo,'clean' FROM ldc_content_api.synthetic_object WHERE asset_id='00000000-0000-4000-8000-000000077711';
    INSERT INTO ldc_content_api.synthetic_object SELECT photo,payload,media_type
        FROM ldc_content_api.synthetic_object WHERE asset_id='00000000-0000-4000-8000-000000077711';
    INSERT INTO ldc_content.album_placement(album_placement_id,display_order,is_cover,content_release_id,media_asset_id)
    VALUES(gen_random_uuid(),1,true,rel,photo);
END $$;

CREATE FUNCTION public.cms_fixture_adjudicate_album() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE loc uuid:=gen_random_uuid();
BEGIN
    INSERT INTO ldc_content.content_locale VALUES(loc,now(),'00000000-0000-4000-8000-000000077701','en');
    INSERT INTO ldc_content.revision_locale_decision(content_revision_id,content_locale_id,authority_reference)
    VALUES('00000000-0000-4000-8000-000000077702',loc,'Disposable locale determination');
END $$;

CREATE FUNCTION public.cms_fixture_proof_review(asset uuid, doc uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT EXISTS(SELECT FROM ldc_content.publication_review WHERE reviewed_asset_id=asset
        AND parent_use_id=doc AND affected_use='finance_proof' AND disposition='pending')
$$;

CREATE FUNCTION public.cms_fixture_equal_times(ids uuid[]) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog AS $$
    UPDATE ldc_content.content_release SET published_at='2020-01-01T00:00:00Z'
    WHERE content_release_id=ANY(ids) AND stage='published'
$$;
REVOKE ALL ON FUNCTION public.cms_fixture_adjudicate_album(),public.cms_fixture_proof_review(uuid,uuid),
    public.cms_fixture_equal_times(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_adjudicate_album(),public.cms_fixture_proof_review(uuid,uuid),
    public.cms_fixture_equal_times(uuid[]) TO ldc_fixture_test;

-- Reproduce the forbidden 063 placement and a still-unexpired legacy ticket.
-- This helper is installed only in the disposable test database.
CREATE FUNCTION public.cms_fixture_private_placement(rel uuid, photo uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE old_handle uuid;
BEGIN
    IF NOT EXISTS (SELECT FROM ldc_content.media_asset
        WHERE media_asset_id=photo AND classification='private' AND purpose='gallery_private')
    THEN RAISE EXCEPTION 'Expected private fixture'; END IF;
    INSERT INTO ldc_content.album_placement(album_placement_id,display_order,is_cover,content_release_id,media_asset_id)
    VALUES(gen_random_uuid(),1,true,rel,photo);
    INSERT INTO ldc_content_api.media_ticket(asset_id,person_id,release_id,purpose,expires_at)
    VALUES(photo,'00000000-0000-4000-8000-000000000101',rel,'gallery_private',now()+interval '60 seconds')
    RETURNING ticket INTO old_handle;
    RETURN old_handle;
END $$;
REVOKE ALL ON FUNCTION public.cms_fixture_private_placement(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_private_placement(uuid,uuid) TO ldc_fixture_test;
