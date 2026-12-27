-- Installed exclusively by the disposable fixture runner, after migration 063.
DO $$
BEGIN
    IF current_database()<>'ldc_008_009_validation' OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
        OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses')<>'' THEN
        RAISE EXCEPTION 'Isolated content test cluster required';
    END IF;
END $$;

INSERT INTO ldc_finance_api.sponsorship_authorization(partner_id,movement_id,editor_person_id,decision_reference)
VALUES ('00000000-0000-4000-8000-000000068100','00000000-0000-4000-8000-000000003401',
    '00000000-0000-4000-8000-000000060400','Synthetic E approval for one editor and partner');
GRANT SELECT(ledger_posting_id) ON ldc_finance.ledger_posting TO ldc_fixture_test;
CREATE POLICY cms_fixture_count ON ldc_finance.ledger_posting FOR SELECT TO ldc_fixture_test USING(true);
INSERT INTO ldc_shared.retention_policy_edition(retention_policy_edition_id,policy_version,purpose,information_class,
    trigger,duration_or_end_condition,authority_evidence,disposition_rule,confirmed_at)
VALUES ('00000000-0000-4000-8000-000000068101','local test','site_media','synthetic bytes','fixture retirement',
    'explicit synthetic disposition','test only','purge',now()-interval '1 day');
INSERT INTO ldc_shared.retention_policy_edition(retention_policy_edition_id,policy_version,purpose,information_class,
    trigger,duration_or_end_condition,authority_evidence,disposition_rule,confirmed_at)
SELECT gen_random_uuid(),'local test',p,'synthetic bytes','fixture retirement','explicit synthetic disposition',
    'test only','purge',now()-interval '1 day' FROM (VALUES ('profile'),('finance_proof')) purposes(p);
CREATE FUNCTION public.cms_fixture_disposition(asset uuid,held boolean) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE decision uuid:=gen_random_uuid(); actor uuid:='00000000-0000-4000-8000-000000000408';
BEGIN
    IF NOT EXISTS(SELECT FROM ldc_content_api.synthetic_object WHERE asset_id=asset) THEN RAISE EXCEPTION 'Synthetic sample required'; END IF;
    INSERT INTO ldc_shared.privacy_disposition(privacy_disposition_id,information_class,decision_basis,action,decided_at,
        affected_scope,trigger_time,decider_actor_id,retention_policy_edition_id)
    VALUES (decision,'synthetic bytes','fixture only','purge',now(),asset::text,now(),actor,(SELECT p.retention_policy_edition_id FROM ldc_shared.retention_policy_edition p JOIN ldc_content.media_asset m ON m.purpose=p.purpose WHERE m.media_asset_id=asset AND p.policy_version='local test'));
    IF held THEN INSERT INTO ldc_shared.retention_hold(retention_hold_id,grounds,effective_from,review_due,
        privacy_disposition_id,authorizer_actor_id) VALUES(gen_random_uuid(),'synthetic hold',now(),current_date+1,decision,actor);
    END IF;
    RETURN decision;
END $$;
REVOKE ALL ON FUNCTION public.cms_fixture_disposition(uuid,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_disposition(uuid,boolean) TO ldc_fixture_test;

CREATE FUNCTION public.cms_fixture_defer(decision uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog AS $$
    INSERT INTO ldc_shared.privacy_disposition(
        privacy_disposition_id,information_class,decision_basis,action,decided_at,affected_scope,
        trigger_time,decider_actor_id,retention_policy_edition_id)
    SELECT gen_random_uuid(),information_class,'fixture supersession','retain',clock_timestamp(),
        affected_scope,trigger_time,decider_actor_id,retention_policy_edition_id
    FROM ldc_shared.privacy_disposition
    WHERE privacy_disposition_id=decision AND decision_basis='fixture only' AND information_class='synthetic bytes'
$$;
REVOKE ALL ON FUNCTION public.cms_fixture_defer(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_defer(uuid) TO ldc_fixture_test;

CREATE FUNCTION public.cms_fixture_attach_proof(asset uuid,reader uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE document uuid:=gen_random_uuid();
BEGIN
    IF NOT EXISTS(SELECT FROM ldc_content_api.synthetic_object WHERE asset_id=asset) THEN RAISE EXCEPTION 'Synthetic sample required'; END IF;
    INSERT INTO ldc_finance.supporting_document(supporting_document_id,evidence_purpose,attached_at,evidence_standing,financial_movement_id,media_asset_id)
    VALUES(document,'expense_proof',now(),'attached','00000000-0000-4000-8000-000000003401',asset);
    INSERT INTO ldc_finance_api.proof_reader VALUES(document,reader,'synthetic evidence approval',now()+interval '1 day',NULL);
    RETURN document;
END $$;
REVOKE ALL ON FUNCTION public.cms_fixture_attach_proof(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_attach_proof(uuid,uuid) TO ldc_fixture_test;

-- Model the E-owned artifact handoff using only the reviewed sample PDF on this disposable cluster.
CREATE FUNCTION public.cms_fixture_report_artifact(parent uuid, sample bytea) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE asset uuid:=gen_random_uuid();
BEGIN
    IF encode(sha256(sample),'hex') <> 'd4d808743b3881c1aaf50489c9a0793a7da27d994d00ed5af25fddeba478baba'
        OR substring(sample for 4) <> convert_to('%PDF','UTF8') THEN RAISE EXCEPTION 'Fixture PDF required'; END IF;
    INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,
        clearance,approval_standing,submitted_at,mime_type,object_version_ref)
    VALUES(asset,'report_exports','pdf',length(sample),'private','quarantined','pending',now(),'application/pdf','synthetic:'||asset);
    INSERT INTO ldc_content_api.synthetic_object VALUES(asset,sample,'application/pdf');
    UPDATE ldc_finance.report_export SET artifact_asset_id=asset
        WHERE report_export_id=parent AND format='pdf' AND outcome='available' AND artifact_asset_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Available fixture export required'; END IF;
    RETURN asset;
END $$;
REVOKE ALL ON FUNCTION public.cms_fixture_report_artifact(uuid,bytea) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_report_artifact(uuid,bytea) TO ldc_fixture_test;

-- Verify the two planned B references on fixture rows without an event or certificate command.
DO $$
DECLARE sample uuid:=gen_random_uuid(); attendance uuid:=gen_random_uuid(); certificate uuid:=gen_random_uuid(); statement uuid:=gen_random_uuid(); export_id uuid:=gen_random_uuid();
BEGIN
    INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,clearance,approval_standing,submitted_at)
    VALUES(sample,'certificate','pdf',16,'restricted','quarantined','pending',now());
    IF EXISTS(SELECT FROM ldc_event.event WHERE event_id='00000000-0000-4000-8000-000000050301' AND cover_asset_id IS NOT NULL) THEN RAISE EXCEPTION 'Expected fixture event without cover'; END IF;
    IF ldc_service.cms_external_reference(sample) THEN RAISE EXCEPTION 'Unexpected external link'; END IF;
    INSERT INTO ldc_event.attendance_record(attendance_record_id,observed_at,method,manual_reason,original_finding,event_registration_id,observer_actor_id)
    VALUES(attendance,now(),'manual','local fixture only','present','00000000-0000-4000-8000-000000050311','00000000-0000-4000-8000-000000000408');
    INSERT INTO ldc_event.event_certificate(event_certificate_id,issued_at,issue_standing,issue_basis,attendance_record_id,rendition_asset_id)
    VALUES(certificate,now(),'issued','local fixture only',attendance,sample);
    IF NOT ldc_service.cms_external_reference(sample) THEN RAISE EXCEPTION 'Certificate reference omitted'; END IF;
    DELETE FROM ldc_event.event_certificate WHERE event_certificate_id=certificate;
    DELETE FROM ldc_event.attendance_record WHERE attendance_record_id=attendance;
    UPDATE ldc_event.event SET cover_asset_id=sample WHERE event_id='00000000-0000-4000-8000-000000050301';
    IF NOT ldc_service.cms_external_reference(sample) THEN RAISE EXCEPTION 'Event cover reference omitted'; END IF;
    UPDATE ldc_event.event SET cover_asset_id=NULL WHERE cover_asset_id=sample;
    INSERT INTO ldc_finance.financial_statement(financial_statement_id,period_kind,from_date,through_date,as_of,report_scope,issued_at,recognition_period_start,next_recognition_period_start)
    VALUES(statement,'monthly',current_date,current_date,now(),'synthetic',now(),now()-interval '1 day',now());
    INSERT INTO ldc_finance.report_export(report_export_id,requested_at,format,outcome,produced_at,financial_statement_id,requester_actor_id,artifact_asset_id)
    VALUES(export_id,now(),'pdf','available',now(),statement,'00000000-0000-4000-8000-000000000408',sample);
    IF NOT ldc_service.cms_external_reference(sample) THEN RAISE EXCEPTION 'Report artifact reference omitted'; END IF;
    DELETE FROM ldc_finance.report_export WHERE report_export_id=export_id;
    DELETE FROM ldc_finance.financial_statement WHERE financial_statement_id=statement;
    DELETE FROM ldc_content.media_asset WHERE media_asset_id=sample;
END $$;
GRANT SELECT ON ldc_shared.privacy_request_asset TO ldc_fixture_test;
CREATE POLICY cms_fixture_privacy_inventory ON ldc_shared.privacy_request_asset FOR SELECT TO ldc_fixture_test USING(true);

GRANT SELECT(role_grant_id,revoked_at),UPDATE(revoked_at) ON ldc_identity.role_grant TO ldc_fixture_test;
CREATE POLICY cms_fixture_approver_read ON ldc_identity.role_grant FOR SELECT TO ldc_fixture_test USING (role_grant_id='00000000-0000-4000-8000-000000060660');
CREATE POLICY cms_fixture_approver_update ON ldc_identity.role_grant FOR UPDATE TO ldc_fixture_test USING(role_grant_id='00000000-0000-4000-8000-000000060660') WITH CHECK(role_grant_id='00000000-0000-4000-8000-000000060660');

CREATE FUNCTION public.cms_fixture_teardown_hold(decision uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog AS $$
    DELETE FROM ldc_shared.retention_hold h USING ldc_shared.privacy_disposition d
    WHERE h.privacy_disposition_id=decision AND d.privacy_disposition_id=decision AND h.grounds='synthetic hold'
        AND d.decision_basis='fixture only' AND d.information_class='synthetic bytes'
$$;
REVOKE ALL ON FUNCTION public.cms_fixture_teardown_hold(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cms_fixture_teardown_hold(uuid) TO ldc_fixture_test;

INSERT INTO ldc_content_api.event_album_authority(event_id,editor_person_id,authority_reference,starts_at,expires_at)
VALUES('00000000-0000-4000-8000-000000003001','00000000-0000-4000-8000-000000060400','Synthetic B-to-D reference',now()-interval '1 day',now()+interval '1 day'),
      ('00000000-0000-4000-8000-000000050301','00000000-0000-4000-8000-000000060400','Synthetic event with a confirmed participant',now()-interval '1 day',now()+interval '1 day');

-- Only the isolated A fixture can supply public approval for the installed synthetic successor.
CREATE FUNCTION governance_test.cms_successor_display(request_id uuid, approved boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE incoming uuid;
BEGIN
    SELECT g.role_grant_id INTO STRICT incoming FROM ldc_identity.presidential_mandate m
    JOIN ldc_identity.role_grant g USING (role_grant_id)
    WHERE m.installed_by_request_id=request_id AND m.mandate_standing='effective'
      AND g.person_id='00000000-0000-4000-8000-000000000106' AND g.role_id='president';
    IF approved THEN
        INSERT INTO ldc_identity.leadership_publication(role_grant_id,public_display_name,approved_at,approval_ref)
        VALUES (incoming,'Approved Fixture Successor',now(),'CMS succession fixture');
    ELSE
        DELETE FROM ldc_identity.leadership_publication
        WHERE role_grant_id=incoming AND approval_ref='CMS succession fixture';
    END IF;
END $$;
REVOKE ALL ON FUNCTION governance_test.cms_successor_display(uuid,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION governance_test.cms_successor_display(uuid,boolean) TO ldc_fixture_test;
