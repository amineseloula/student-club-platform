-- Create a real 063 publication and an independently approved future schedule
-- before the corrective migration. Executed only on a guarded 063 upgrade.
DO $$
DECLARE
    item uuid:=gen_random_uuid();
    loc uuid:=gen_random_uuid();
    rev uuid:=gen_random_uuid();
    live uuid:=gen_random_uuid();
    due uuid:=gen_random_uuid();
    scheduler uuid;
    approver uuid;
    instant timestamptz:=now()+interval '7 days';
BEGIN
    IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
        OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>''
        OR EXISTS (SELECT FROM pg_attribute WHERE attrelid='ldc_content.content_release'::regclass
                   AND attname='schedule_generation') THEN RAISE EXCEPTION 'Expected disposable 063'; END IF;
    scheduler:=ldc_content_api.ensure_historical_actor('00000000-0000-4000-8000-000000060100');
    approver:=ldc_content_api.ensure_historical_actor('00000000-0000-4000-8000-000000060600');
    INSERT INTO ldc_content.content_item(content_item_id,content_kind,slug,created_at)
        VALUES(item,'article','upgrade-existing',now());
    INSERT INTO ldc_content.content_locale VALUES(loc,now(),item,'en');
    INSERT INTO ldc_content.content_revision(content_revision_id,content_locale_id,editor_actor_id,
        recorded_at,title,localized_version_id,version_number)
        VALUES(rev,loc,scheduler,now(),'Before correction',gen_random_uuid(),1);
    INSERT INTO ldc_content.content_release(content_release_id,content_item_id,stage,visibility,featured,published_at,
        scheduled_for,publisher_actor_id,schedule_issuer,base_release_id)
        VALUES(live,item,'published','public',false,now(),NULL,scheduler,NULL,NULL),
        (due,item,'scheduled','public',false,NULL,instant,scheduler,'https://auth.fixture.invalid/auth/v1',live);
    INSERT INTO ldc_content.release_wording VALUES(live,rev),(due,rev);
    INSERT INTO ldc_content.release_schedule_approval(release_schedule_approval_id,content_release_id,
        approver_actor_id,approved_at,scheduled_for) VALUES(gen_random_uuid(),due,approver,now(),instant);
END $$;
