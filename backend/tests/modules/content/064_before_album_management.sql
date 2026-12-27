-- A real pre-065 album with an older edition and one withdrawn use.
DO $$
DECLARE
    item uuid:=gen_random_uuid(); loc uuid:=gen_random_uuid(); rev uuid:=gen_random_uuid();
    live uuid:=gen_random_uuid(); previous uuid:=gen_random_uuid(); author uuid;
    photo uuid:=gen_random_uuid(); subject uuid:=gen_random_uuid();
    consent uuid:=gen_random_uuid(); withdrawal uuid:=gen_random_uuid();
BEGIN
    IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
        OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>''
        OR EXISTS (SELECT FROM pg_attribute WHERE attrelid='ldc_content.content_release'::regclass
            AND attname='placement_version') THEN RAISE EXCEPTION 'Expected disposable 064'; END IF;
    author:=ldc_content_api.ensure_historical_actor('00000000-0000-4000-8000-000000060100');
    INSERT INTO ldc_content.content_item(content_item_id,content_kind,slug,created_at)
        VALUES(item,'album','album-before-upgrade',now());
    INSERT INTO ldc_content.content_locale VALUES(loc,now(),item,'en');
    INSERT INTO ldc_content.content_revision(content_revision_id,content_locale_id,editor_actor_id,
        recorded_at,title,localized_version_id,version_number)
        VALUES(rev,loc,author,now(),'Existing album',gen_random_uuid(),1);
    INSERT INTO ldc_content.content_release(content_release_id,content_item_id,stage,visibility,featured,
        published_at,archived_at,publisher_actor_id)
        VALUES(previous,item,'archived','restricted',false,now()-interval '2 days',now(),author),
              (live,item,'published','restricted',false,now(),NULL,author);
    INSERT INTO ldc_content.release_wording VALUES(previous,rev),(live,rev);
    INSERT INTO ldc_content.album_access_grant(album_access_grant_id,content_release_id,person_id,
        issuer_actor_id,starts_at,authority_evidence)
        VALUES(gen_random_uuid(),live,'00000000-0000-4000-8000-000000060600',author,now(),'Synthetic grant');
    INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,
        clearance,approval_standing,submitted_at,mime_type,object_version_ref,scan_status)
    SELECT photo,'gallery_private','image',length(payload),'restricted','cleared','approved',now(),'image/png',
        'synthetic:'||photo,'clean' FROM ldc_content_api.synthetic_object WHERE asset_id='00000000-0000-4000-8000-000000077711';
    INSERT INTO ldc_content_api.synthetic_object SELECT photo,payload,media_type
        FROM ldc_content_api.synthetic_object WHERE asset_id='00000000-0000-4000-8000-000000077711';
    INSERT INTO ldc_content.album_placement(album_placement_id,display_order,is_cover,caption,content_release_id,media_asset_id)
        VALUES(gen_random_uuid(),4,true,'Existing cover',live,photo);
    INSERT INTO ldc_content.media_subject(media_subject_id,protected_designation) VALUES(subject,'Synthetic subject');
    INSERT INTO ldc_content.depiction VALUES(gen_random_uuid(),now(),'Synthetic depiction',subject,photo);
    INSERT INTO ldc_content.consent_grant(consent_grant_id,granted_at,evidence_description,authorized_purpose,media_subject_id)
        VALUES(consent,now(),'Synthetic consent','gallery_private',subject);
    INSERT INTO ldc_content.consent_asset_scope VALUES(consent,photo);
    INSERT INTO ldc_content.consent_withdrawal VALUES(withdrawal,now(),'all','Synthetic withdrawal',consent);
    PERFORM ldc_content_api.open_withdrawal_reviews(consent,withdrawal,now());
    IF NOT EXISTS (SELECT FROM ldc_content.publication_review WHERE content_release_id=live AND disposition='pending'
        AND affected_use='album') THEN RAISE EXCEPTION 'Missing review'; END IF;
END $$;

CREATE FUNCTION public.album_evidence() RETURNS jsonb LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT jsonb_build_array(
        (SELECT jsonb_agg(to_jsonb(r)-'placement_version' ORDER BY content_release_id) FROM ldc_content.content_release r),
        (SELECT jsonb_agg(p ORDER BY album_placement_id) FROM ldc_content.album_placement p),
        (SELECT jsonb_agg(g ORDER BY album_access_grant_id) FROM ldc_content.album_access_grant g),
        (SELECT jsonb_agg(c ORDER BY consent_grant_id) FROM ldc_content.consent_grant c),
        (SELECT jsonb_agg(w ORDER BY consent_withdrawal_id) FROM ldc_content.consent_withdrawal w),
        (SELECT jsonb_agg(v ORDER BY publication_review_id) FROM ldc_content.publication_review v))
$$;
REVOKE ALL ON FUNCTION public.album_evidence() FROM PUBLIC;
CREATE TABLE public.album_before AS SELECT public.album_evidence() evidence;
REVOKE ALL ON public.album_before FROM PUBLIC;
