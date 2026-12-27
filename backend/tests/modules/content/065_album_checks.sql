DO $$
BEGIN
    IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
        OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>'' THEN RAISE EXCEPTION 'Only disposable clusters'; END IF;
    IF to_regprocedure('ldc_content_api.remove_placements(uuid,jsonb,uuid)') IS NOT NULL
        OR has_function_privilege('ldc_app_runtime','ldc_content_api.media_command_063(jsonb,text,jsonb,uuid)','EXECUTE')
        OR has_function_privilege('ldc_app_runtime','ldc_content_api.command_064(jsonb,text,jsonb,uuid)','EXECUTE')
        OR has_table_privilege('ldc_app_runtime','ldc_content.album_placement','DELETE')
    THEN RAISE EXCEPTION 'Unguarded album operation'; END IF;
    IF to_regclass('public.album_before') IS NOT NULL THEN
        IF (SELECT evidence FROM public.album_before) IS DISTINCT FROM public.album_evidence()
            OR EXISTS (SELECT FROM ldc_content.content_release WHERE placement_version IS NULL)
        THEN RAISE EXCEPTION '064 album evidence changed'; END IF;
    END IF;
END $$;

-- Only the disposable fixture connection can inspect withheld rows.
CREATE FUNCTION public.album_state(rel uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT jsonb_build_object(
        'version',(SELECT placement_version FROM ldc_content.content_release WHERE content_release_id=rel),
        'rows',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY display_order) FROM ldc_content.album_placement p
            WHERE content_release_id=rel),'[]'),
        'history',coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY album_placement_id,media_asset_id)
            FROM ldc_content_api.placement_history h WHERE content_release_id=rel),'[]'),
        'reviews',coalesce((SELECT jsonb_agg(to_jsonb(r) ORDER BY publication_review_id)
            FROM ldc_content.publication_review r WHERE content_release_id=rel),'[]'),
        'writes',(SELECT count(*) FROM ldc_shared.audit_event WHERE action='set_placements'
            AND subject_description LIKE '%'||rel::text||'%'))
$$;
REVOKE ALL ON FUNCTION public.album_state(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.album_state(uuid) TO ldc_fixture_test;
