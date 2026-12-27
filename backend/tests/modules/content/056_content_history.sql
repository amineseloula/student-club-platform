-- The old FK accepted a self-reference and references to another revision.
INSERT INTO ldc_content.content_item(content_item_id,content_kind,created_at) VALUES('00000000-0000-4000-8000-000000066001','article',now());
INSERT INTO ldc_content.content_locale VALUES('00000000-0000-4000-8000-000000066002',now(),'00000000-0000-4000-8000-000000066001','en');
INSERT INTO ldc_content.content_revision(content_revision_id,recorded_at,localized_version_id,title,content_locale_id,editor_actor_id)
SELECT id::uuid,'2020-01-01',gen_random_uuid(),'Historical fixture',parent::uuid,
       (SELECT historical_actor_id FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1)
FROM (VALUES ('00000000-0000-4000-8000-000000066002','00000000-0000-4000-8000-000000066002'),('00000000-0000-4000-8000-000000066003','00000000-0000-4000-8000-000000066002'),('00000000-0000-4000-8000-000000066004','00000000-0000-4000-8000-000000066004')) AS fixture(id,parent);
CREATE TABLE public.cms_fixture_legacy_assets AS SELECT media_asset_id,clearance,approval_standing,object_version_ref
FROM ldc_content.media_asset WHERE clearance IN ('public_cleared','cleared','internal_only');

CREATE TABLE public.cms_history_snapshot AS
SELECT 'revision' kind,content_revision_id id,to_jsonb(r) original FROM ldc_content.content_revision r
UNION ALL SELECT 'locale',content_locale_id,to_jsonb(l) FROM ldc_content.content_locale l
UNION ALL SELECT 'asset',media_asset_id,to_jsonb(a) FROM ldc_content.media_asset a
UNION ALL SELECT 'person',person_id,to_jsonb(p) FROM ldc_identity.person p
UNION ALL SELECT 'movement',financial_movement_id,to_jsonb(m) FROM ldc_finance.financial_movement m
UNION ALL SELECT 'contact',contact_conversation_id,to_jsonb(c) FROM ldc_comms.contact_conversation c;
DO $$
DECLARE i uuid:='00000000-0000-4000-8000-000000077701';
v uuid:='00000000-0000-4000-8000-000000077702';
r uuid:='00000000-0000-4000-8000-000000077703';
BEGIN
IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
 OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>'' THEN RAISE EXCEPTION 'Only disposable cluster'; END IF;
INSERT INTO ldc_content.content_item(content_item_id,content_kind,created_at) VALUES(i,'album',now());
INSERT INTO ldc_content.content_revision(content_revision_id,recorded_at,localized_version_id,title,content_locale_id,editor_actor_id)
SELECT v,now(),gen_random_uuid(),'Unresolved legacy album',v,(SELECT historical_actor_id FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1);
INSERT INTO ldc_content.content_release(content_release_id,content_item_id,stage,visibility,featured,published_at)
VALUES(r,i,'published','public',false,now());
INSERT INTO ldc_content.release_wording(content_release_id,content_revision_id) VALUES(r,v);
END $$;
