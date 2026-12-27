-- Test a published historical link before adjudication without changing the upgrade snapshot.
SAVEPOINT unresolved_link;
DO $$
DECLARE
    source_item uuid:=gen_random_uuid();
    source_locale uuid:=gen_random_uuid();
    source_revision uuid:=gen_random_uuid();
    source_release uuid:=gen_random_uuid();
    target_release uuid:=gen_random_uuid();
    target_item uuid:='00000000-0000-4000-8000-000000066001';
    unresolved uuid:='00000000-0000-4000-8000-000000066004';
BEGIN
    UPDATE ldc_content.content_item SET slug='historical-target' WHERE content_item_id=target_item;
    INSERT INTO ldc_content.content_item(content_item_id,content_kind,created_at,slug)
        VALUES(source_item,'news',now(),'historical-source');
    INSERT INTO ldc_content.content_locale VALUES(source_locale,now(),source_item,'en');
    INSERT INTO ldc_content.content_revision(content_revision_id,recorded_at,localized_version_id,title,
        content_locale_id,editor_actor_id,version_number)
        SELECT source_revision,now(),gen_random_uuid(),'Visible news',source_locale,editor_actor_id,1
        FROM ldc_content.content_revision WHERE content_revision_id=unresolved;
    INSERT INTO ldc_content.content_release(content_release_id,content_item_id,stage,visibility,featured,published_at)
        VALUES(source_release,source_item,'published','public',false,now()),
              (target_release,target_item,'published','public',false,now());
    INSERT INTO ldc_content.release_wording(content_release_id,content_revision_id)
        VALUES(source_release,source_revision),(target_release,unresolved);
    INSERT INTO ldc_content.release_related_article VALUES(source_release,target_item);
    IF ldc_content_api.public_content('historical-target') IS NOT NULL
      OR ldc_content_api.public_content('historical-source')->'related_articles' IS DISTINCT FROM '[]'::jsonb THEN
        RAISE EXCEPTION 'Unresolved historical wording or link became public';
    END IF;
END $$;
ROLLBACK TO SAVEPOINT unresolved_link;
RELEASE SAVEPOINT unresolved_link;

DO $$
BEGIN
    IF NOT EXISTS(SELECT FROM ldc_content.content_revision WHERE content_revision_id='00000000-0000-4000-8000-000000066002' AND content_locale_id='00000000-0000-4000-8000-000000066002' AND version_number=1)
        OR NOT EXISTS(SELECT FROM ldc_content.content_revision WHERE content_revision_id='00000000-0000-4000-8000-000000066003' AND original_locale_reference='00000000-0000-4000-8000-000000066002' AND version_number=2)
        OR NOT EXISTS(SELECT FROM ldc_content.content_revision WHERE content_revision_id='00000000-0000-4000-8000-000000066004' AND content_locale_id IS NULL AND original_locale_reference='00000000-0000-4000-8000-000000066004')
        OR NOT EXISTS(SELECT FROM public.cms_fixture_legacy_assets)
        OR EXISTS(SELECT FROM public.cms_fixture_legacy_assets prior JOIN ldc_content.media_asset a USING(media_asset_id)
            WHERE a.scan_status<>'unavailable' OR a.quarantine_reason IS DISTINCT FROM 'prior_scan_evidence_unavailable')
        OR EXISTS(SELECT * FROM public.cms_fixture_legacy_assets EXCEPT SELECT media_asset_id,clearance,approval_standing,object_version_ref FROM ldc_content.media_asset)
        THEN RAISE EXCEPTION 'Historical CMS preservation failed'; END IF;
    IF EXISTS(SELECT FROM public.cms_history_snapshot h WHERE NOT EXISTS (
        SELECT FROM (
            SELECT 'revision' kind,content_revision_id id,to_jsonb(r)||jsonb_build_object('content_locale_id',original_locale_reference) present
              FROM ldc_content.content_revision r
            UNION ALL SELECT 'locale',content_locale_id,to_jsonb(l) FROM ldc_content.content_locale l
            UNION ALL SELECT 'asset',media_asset_id,to_jsonb(a) FROM ldc_content.media_asset a
            UNION ALL SELECT 'person',person_id,to_jsonb(p) FROM ldc_identity.person p
            UNION ALL SELECT 'movement',financial_movement_id,to_jsonb(m) FROM ldc_finance.financial_movement m
            UNION ALL SELECT 'contact',contact_conversation_id,to_jsonb(c) FROM ldc_comms.contact_conversation c
        ) current WHERE current.kind=h.kind AND current.id=h.id AND current.present @> h.original
    )) THEN RAISE EXCEPTION 'Historical row or provenance changed'; END IF;
    INSERT INTO ldc_content.revision_locale_decision(content_revision_id,content_locale_id,authority_reference)
        VALUES('00000000-0000-4000-8000-000000066004','00000000-0000-4000-8000-000000066002','synthetic adjudication fixture only');
    IF NOT EXISTS(SELECT FROM ldc_content.content_revision WHERE content_revision_id='00000000-0000-4000-8000-000000066004' AND original_locale_reference='00000000-0000-4000-8000-000000066004'
        AND content_locale_id='00000000-0000-4000-8000-000000066002' AND version_number=3) THEN RAISE EXCEPTION 'Adjudication failed'; END IF;
END $$;
DROP TABLE public.cms_fixture_legacy_assets;
DROP TABLE public.cms_history_snapshot;
