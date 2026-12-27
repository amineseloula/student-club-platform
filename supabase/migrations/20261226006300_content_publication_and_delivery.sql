-- Local release execution uses the same A-owned live eligibility facts as an interactive publisher.
SET LOCAL search_path=pg_catalog;
SET LOCAL ROLE ldc_actor_reader;
CREATE FUNCTION ldc_access.cms_can_publish(p_person uuid,p_issuer text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT EXISTS (
        SELECT FROM ldc_access.active_institutional_accounts_v1(p_issuer,statement_timestamp()) account
        JOIN ldc_identity.student_identity s ON s.person_id=account.person_id
        CROSS JOIN LATERAL ldc_access.effective_identity_grants_v1(p_person,p_issuer,statement_timestamp(),
            ldc_identity_api.verified_request_at(s.student_identity_id,statement_timestamp()) IS NOT NULL,
            (SELECT CASE WHEN count(*)=1 THEN (array_agg(t.annual_membership_id))[1] END
             FROM ldc_identity_api.effective_annual_terms(statement_timestamp()) t
             WHERE t.student_identity_id=s.student_identity_id)) g
        WHERE account.person_id=p_person AND (g.permission,g.operation,g.scope)=('content.publish','publish','content')
    );
$$;
REVOKE ALL ON FUNCTION ldc_access.cms_can_publish(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_access.cms_can_publish(uuid,text) TO ldc_content_owner;
RESET ROLE;

GRANT REFERENCES(event_id) ON ldc_event.event TO ldc_content_owner;
GRANT REFERENCES(media_asset_id) ON ldc_content.media_asset TO ldc_content_owner;
ALTER TABLE ldc_content.content_release ADD schedule_issuer text, ADD failure_reason text, ADD base_release_id uuid REFERENCES ldc_content.content_release;
ALTER TABLE ldc_content.album_placement ADD captions jsonb NOT NULL DEFAULT '{}';
ALTER TABLE ldc_content.publication_review ADD parent_use_id uuid;
-- A known clearance is not scanner evidence. Legacy C/E consumers keep their own clearance contracts.
UPDATE ldc_content.media_asset SET quarantine_reason='prior_scan_evidence_unavailable'
WHERE clearance IN ('cleared','public_cleared','internal_only') AND scan_status='unavailable';

SET LOCAL ROLE ldc_content_owner;
CREATE TABLE ldc_content_api.synthetic_object (
    asset_id uuid PRIMARY KEY REFERENCES ldc_content.media_asset,
    payload bytea NOT NULL, media_type text NOT NULL
);
CREATE FUNCTION ldc_content_api.validate_fixture_object() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE asset ldc_content.media_asset%ROWTYPE; detected text;
BEGIN
    SELECT * INTO STRICT asset FROM ldc_content.media_asset WHERE media_asset_id=NEW.asset_id;
    detected := CASE
        WHEN substring(NEW.payload for 8) = decode('89504e470d0a1a0a','hex') THEN 'image/png'
        WHEN substring(NEW.payload for 3) = decode('ffd8ff','hex') THEN 'image/jpeg'
        WHEN substring(NEW.payload for 5) = convert_to('%PDF-','UTF8') THEN 'application/pdf'
    END;
    IF detected IS NULL OR detected<>NEW.media_type OR detected<>asset.mime_type
       OR asset.media_kind IS DISTINCT FROM (CASE WHEN detected='application/pdf' THEN 'pdf' ELSE 'image' END)
       OR asset.measured_size IS DISTINCT FROM octet_length(NEW.payload)
       OR octet_length(NEW.payload) > (CASE WHEN asset.purpose='profile' THEN 2097152 ELSE 5242880 END)
       OR (asset.purpose IN ('profile','gallery_private') AND detected='application/pdf')
       OR (asset.sha256_digest IS NOT NULL AND asset.sha256_digest<>encode(sha256(NEW.payload),'hex')) THEN
        RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='invalid_input';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER validate_fixture_object BEFORE INSERT OR UPDATE ON ldc_content_api.synthetic_object
FOR EACH ROW EXECUTE FUNCTION ldc_content_api.validate_fixture_object();
CREATE TABLE ldc_content_api.media_ticket (
    ticket uuid PRIMARY KEY DEFAULT gen_random_uuid(), asset_id uuid NOT NULL,
    person_id uuid NOT NULL, release_id uuid, purpose text NOT NULL, expires_at timestamptz NOT NULL
);
CREATE TABLE ldc_content_api.placement_history AS
    SELECT p.*,clock_timestamp() AS removed_at,NULL::uuid AS removed_by FROM ldc_content.album_placement p WITH NO DATA;
CREATE INDEX placement_history_asset ON ldc_content_api.placement_history(media_asset_id);
-- Only the integration authority can import B's scoped event reference approvals.
-- Until B provides live decisions, the disposable fixture is the sole producer.
CREATE TABLE ldc_content_api.event_album_authority (
    event_id uuid NOT NULL REFERENCES ldc_event.event, editor_person_id uuid NOT NULL,
    authority_reference text NOT NULL CHECK(trim(authority_reference)<>''), starts_at timestamptz NOT NULL,
    expires_at timestamptz NOT NULL CHECK(expires_at>starts_at), revoked_at timestamptz,
    PRIMARY KEY(event_id,editor_person_id)
);
CREATE TABLE ldc_content_api.write_result (receipt_id uuid PRIMARY KEY, result jsonb NOT NULL);
REVOKE ALL ON ALL TABLES IN SCHEMA ldc_content_api FROM PUBLIC,anon,authenticated,service_role,ldc_app_runtime,ldc_worker_runtime;

CREATE FUNCTION ldc_content_api.fence_schedules(item uuid, keep uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=item FOR UPDATE;
    UPDATE ldc_content.release_schedule_approval a SET invalidated_at=clock_timestamp()
    FROM ldc_content.content_release r WHERE r.content_item_id=item AND r.stage='scheduled'
        AND r.content_release_id<>keep AND a.content_release_id=r.content_release_id AND a.invalidated_at IS NULL;
    UPDATE ldc_content.content_release SET stage='archived',archived_at=clock_timestamp(),failure_reason='superseded'
        WHERE content_item_id=item AND stage='scheduled' AND content_release_id<>keep;
END $$;

CREATE FUNCTION ldc_content_api.publish_locked(release_id uuid,publisher uuid,correlation uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE r ldc_content.content_release%ROWTYPE;
DECLARE person uuid;
BEGIN
    SELECT * INTO STRICT r FROM ldc_content.content_release WHERE content_release_id=release_id FOR UPDATE;
    IF r.stage NOT IN ('draft','scheduled') THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
    IF r.base_release_id IS DISTINCT FROM (SELECT content_release_id FROM ldc_content.content_release
        WHERE content_item_id=r.content_item_id AND stage='published' AND archived_at IS NULL
        ORDER BY published_at DESC NULLS LAST,content_release_id DESC LIMIT 1) THEN
        RAISE EXCEPTION USING ERRCODE='40001', MESSAGE='conflict';
    END IF;
    IF r.stage='scheduled' AND (r.scheduled_for>clock_timestamp() OR NOT EXISTS(
        SELECT FROM ldc_content.release_schedule_approval a
        JOIN ldc_shared.historical_actor h ON h.historical_actor_id=a.approver_actor_id
        JOIN ldc_shared.historical_actor scheduler ON scheduler.historical_actor_id=r.publisher_actor_id
        WHERE a.content_release_id=release_id AND a.invalidated_at IS NULL AND a.scheduled_for=r.scheduled_for
          AND h.person_id<>scheduler.person_id AND ldc_access.cms_can_publish(h.person_id,r.schedule_issuer)
          AND ldc_access.cms_can_publish(scheduler.person_id,r.schedule_issuer))) THEN
        RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='schedule_approval_required';
    END IF;
    IF NOT EXISTS(SELECT FROM ldc_content.release_wording WHERE content_release_id=release_id)
        OR EXISTS(SELECT FROM ldc_content.release_wording w JOIN ldc_content.content_revision rev USING(content_revision_id)
            LEFT JOIN ldc_content.content_locale l USING(content_locale_id) WHERE w.content_release_id=release_id
            GROUP BY l.content_item_id,l.language_code HAVING l.content_item_id IS DISTINCT FROM r.content_item_id OR count(*)>1)
        OR EXISTS(SELECT FROM (
            SELECT media_asset_id,'site_media' AS purpose FROM ldc_content.release_embed WHERE content_release_id=release_id
            UNION ALL SELECT media_asset_id,'gallery_private' FROM ldc_content.album_placement WHERE content_release_id=release_id
        ) use JOIN ldc_content.media_asset a USING(media_asset_id)
        WHERE a.purpose<>use.purpose OR (r.visibility='public' AND a.classification<>'public')
          OR NOT ldc_content_api.asset_is_usable(a.media_asset_id)
          OR NOT ldc_content_api.subject_consent_valid(a.media_asset_id,release_id)) THEN
        RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
    END IF;
    PERFORM ldc_content_api.fence_schedules(r.content_item_id,release_id);
    UPDATE ldc_content.content_release SET stage='archived',archived_at=clock_timestamp()
        WHERE content_item_id=r.content_item_id AND stage='published' AND content_release_id<>release_id;
    UPDATE ldc_content.content_release SET stage='published',published_at=clock_timestamp(),publisher_actor_id=publisher
        WHERE content_release_id=release_id;
    SELECT person_id INTO STRICT person FROM ldc_shared.historical_actor WHERE historical_actor_id=publisher;
    PERFORM ldc_service.write_audit(person,'publish','content_release',release_id,correlation,'published','scoped_publication');
END $$;

CREATE FUNCTION ldc_content_api.run_due_publication() RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE r ldc_content.content_release%ROWTYPE;
BEGIN
    SELECT scheduled.* INTO r FROM ldc_content.content_release scheduled JOIN ldc_content.content_item item USING(content_item_id)
        WHERE scheduled.stage='scheduled' AND scheduled.scheduled_for<=clock_timestamp()
        ORDER BY scheduled.scheduled_for,scheduled.content_release_id FOR UPDATE OF item SKIP LOCKED LIMIT 1;
    IF NOT FOUND THEN RETURN false; END IF;
    BEGIN
        PERFORM ldc_content_api.publish_locked(r.content_release_id,r.publisher_actor_id,gen_random_uuid());
    EXCEPTION WHEN insufficient_privilege OR invalid_parameter_value OR serialization_failure THEN
        UPDATE ldc_content.content_release SET stage='failed',failure_reason=SQLERRM WHERE content_release_id=r.content_release_id;
        UPDATE ldc_content.release_schedule_approval SET invalidated_at=clock_timestamp()
            WHERE content_release_id=r.content_release_id AND invalidated_at IS NULL;
    END;
    RETURN true;
END $$;
GRANT USAGE ON SCHEMA ldc_content_api TO ldc_worker_runtime;
GRANT EXECUTE ON FUNCTION ldc_content_api.run_due_publication() TO ldc_worker_runtime;

CREATE FUNCTION ldc_content_api.album_cover(rel uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT p.media_asset_id FROM ldc_content.album_placement p
    JOIN ldc_content.content_release r USING(content_release_id)
    JOIN ldc_content.media_asset a USING(media_asset_id)
    WHERE p.content_release_id=rel AND p.is_cover AND a.purpose='gallery_private' AND a.media_kind='image'
      AND (r.visibility<>'public' OR a.classification='public')
      AND ldc_content_api.asset_is_usable(p.media_asset_id)
      AND ldc_content_api.subject_consent_valid(p.media_asset_id, rel)
    ORDER BY p.display_order LIMIT 1
$$;

CREATE FUNCTION ldc_content_api.public_catalog(kind text,lang text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT coalesce(jsonb_agg(fragment || CASE WHEN kind='album' THEN
        jsonb_build_object('cover_asset_id',ldc_content_api.album_cover((fragment->>'release_id')::uuid))
        ELSE '{}'::jsonb END ORDER BY (fragment->>'featured')::boolean DESC,
        fragment->>'published_at' DESC,fragment->>'slug'),'[]')
    FROM (SELECT ldc_content_api.public_content(i.slug,lang) fragment FROM ldc_content.content_item i
        WHERE (i.content_kind=kind OR (kind='journal' AND i.content_kind IN ('article','news')))) rows
    WHERE fragment IS NOT NULL
$$;
GRANT EXECUTE ON FUNCTION ldc_content_api.public_catalog(text,text) TO ldc_app_runtime;
RESET ROLE;

SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.asset_allowed(person uuid,asset uuid,requested text,rel uuid) RETURNS boolean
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
                  AND EXISTS (SELECT FROM ldc_content.album_placement a WHERE a.content_release_id=rel AND a.media_asset_id=asset)
                  AND (r.visibility='public' AND m.classification='public' OR r.visibility<>'public' AND EXISTS (
                      SELECT FROM ldc_content.album_access_grant g WHERE g.content_release_id=rel AND g.person_id=person
                      AND g.revoked_at IS NULL AND g.starts_at<=statement_timestamp() AND (g.ends_at IS NULL OR g.ends_at>statement_timestamp())))
                )))
    )
$$;
CREATE FUNCTION ldc_content_api.object_bytes(asset uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT jsonb_build_object('data',encode(payload,'base64'),'mime',media_type)
      FROM ldc_content_api.synthetic_object WHERE asset_id=asset
$$;
CREATE FUNCTION ldc_content_api.release_media(identity jsonb,rel uuid,asset uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE person uuid;
BEGIN
    IF identity IS NOT NULL THEN person:=(ldc_content_api.resolve_verified_actor(identity,'release.media')->>'person_id')::uuid; END IF;
    IF EXISTS(SELECT FROM ldc_content.media_asset a WHERE a.media_asset_id=asset
        AND ldc_content_api.asset_allowed(person,asset,a.purpose,rel)) THEN RETURN ldc_content_api.object_bytes(asset); END IF;
    RETURN NULL;
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.release_media(jsonb,uuid,uuid) TO ldc_app_runtime;
CREATE FUNCTION ldc_content_api.ticket_command(actor jsonb,aal text,op text,b jsonb) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE person uuid:=(actor->>'person_id')::uuid; asset uuid := (b->>'asset_id')::uuid; rel uuid:=(b->>'release_id')::uuid;
 t ldc_content_api.media_ticket%ROWTYPE; ttl integer:=least(60,greatest(1,(b->>'ttl_seconds')::integer)); allowed boolean;
BEGIN
    IF op='asset.redeem' THEN
        SELECT * INTO t FROM ldc_content_api.media_ticket WHERE ticket=(b->>'ticket')::uuid AND person_id=person AND expires_at>clock_timestamp();
        IF FOUND AND (ldc_content_api.asset_allowed(person,t.asset_id,t.purpose,t.release_id)
            OR ldc_content_api.finance_use(actor,aal,t.purpose,t.release_id,t.asset_id)) THEN
            RETURN ldc_content_api.object_bytes(t.asset_id);
        END IF;
    ELSE
        allowed:=ldc_content_api.asset_allowed(person,asset,b->>'purpose',rel) OR ldc_content_api.finance_use(actor,aal,b->>'purpose',rel,asset);
        IF op='asset.check' THEN RETURN to_jsonb(allowed); END IF;
        IF allowed AND op='asset.issue' THEN
            INSERT INTO ldc_content_api.media_ticket(asset_id,person_id,release_id,purpose,expires_at)
                VALUES(asset,person,rel,b->>'purpose',clock_timestamp()+make_interval(secs=>ttl)) RETURNING * INTO t;
            RETURN jsonb_build_object('media_asset_id',asset,'handle',t.ticket,'expires_in_seconds',ttl);
        END IF;
    END IF;
    RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden';
END $$;
RESET ROLE;


SET LOCAL ROLE ldc_content_owner;
-- Only the two independently reviewed Package C local samples return clean.
CREATE FUNCTION ldc_content_api.fixture_scan(asset uuid) RETURNS text LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT coalesce((SELECT CASE WHEN encode(sha256(payload),'hex') IN ('cc8d61904674ec7bdea964461973547c74b6f454e1fda0a89fe4311f4fb89d53','d4d808743b3881c1aaf50489c9a0793a7da27d994d00ed5af25fddeba478baba') THEN 'clean' ELSE 'rejected' END
        FROM ldc_content_api.synthetic_object WHERE asset_id=asset),'unavailable')
$$;
RESET ROLE;

GRANT EXECUTE ON FUNCTION ldc_service.completed_identity_request(text,uuid,uuid,jsonb),
    ldc_service.complete_identity_request(text,uuid,uuid,jsonb,uuid) TO ldc_content_owner;
SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.receipt_lookup(op text,person uuid,k uuid,b jsonb) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE receipt uuid;
BEGIN
    IF k IS NULL THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='idempotency_key_required'; END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(op||person::text||k::text,0));
    receipt:=ldc_service.completed_identity_request('cms.'||op,person,k,b);
    RETURN (SELECT result FROM ldc_content_api.write_result WHERE receipt_id=receipt);
END $$;
CREATE FUNCTION ldc_content_api.receipt_save(op text,person uuid,k uuid,b jsonb,outcome jsonb) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE receipt uuid:=gen_random_uuid();
BEGIN
    IF k IS NOT NULL THEN
        PERFORM ldc_service.complete_identity_request('cms.'||op,person,k,b,receipt);
        INSERT INTO ldc_content_api.write_result VALUES(receipt,outcome);
    END IF;
    RETURN outcome;
END $$;
RESET ROLE;


SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.workspace(actor jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog AS $$
DECLARE editor boolean:=ldc_content_api.has_permission(actor,'content.edit') OR ldc_content_api.has_permission(actor,'content.publish');
 media boolean:=ldc_content_api.has_permission(actor,'media.manage');
 consent boolean:=ldc_content_api.has_permission(actor,'consent.manage');
BEGIN
    IF NOT(editor OR media OR consent) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    RETURN jsonb_build_object(
      'items',coalesce((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.slug) FROM ldc_content.content_item i WHERE editor),'[]'),
      'releases',coalesce((SELECT jsonb_agg(jsonb_build_object('id',content_release_id,'item',content_item_id,
        'stage',stage,'scheduled_for',scheduled_for,'failure_reason',failure_reason) ORDER BY content_release_id)
        FROM ldc_content.content_release WHERE editor),'[]'),
      'assets',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_asset_id,'purpose',purpose,
        'scan',scan_status,'clearance',clearance,'deleted',soft_deleted_at IS NOT NULL) ORDER BY submitted_at DESC)
        FROM ldc_content.media_asset WHERE media OR consent OR editor AND purpose IN ('gallery_private','site_media')),'[]'),
      'subjects',coalesce((SELECT jsonb_agg(jsonb_build_object('id',media_subject_id,'name',protected_designation)) FROM ldc_content.media_subject WHERE consent),'[]'),
      'consents',coalesce((SELECT jsonb_agg(jsonb_build_object('id',consent_grant_id,'subject',media_subject_id,'purpose',authorized_purpose))
           FROM ldc_content.consent_grant WHERE consent),'[]'),
      'placements',coalesce((SELECT jsonb_agg(jsonb_build_object('release',p.content_release_id,'media_asset_id',p.media_asset_id,
        'display_order',p.display_order,'caption',p.caption,'captions',p.captions,'is_cover',p.is_cover) ORDER BY p.display_order)
        FROM ldc_content.album_placement p WHERE editor),'[]'),
      'album_grants',coalesce((SELECT jsonb_agg(jsonb_build_object('id',g.album_access_grant_id,'release',g.content_release_id,'person',g.person_id))
        FROM ldc_content.album_access_grant g WHERE editor AND g.revoked_at IS NULL),'[]'),
      'sponsorships',coalesce((SELECT jsonb_agg(to_jsonb(s)) FROM ldc_content.sponsorship s WHERE editor),'[]'),
      'partners',coalesce((SELECT jsonb_agg(jsonb_build_object('id',partner_id,'name',recognized_name,'description',relationship_description,'standing',partner_standing,'starts_on',starts_on,'ends_on',ends_on))
        FROM ldc_content.partner WHERE editor),'[]'));
END $$;
RESET ROLE;

SET LOCAL ROLE ldc_finance_owner;
-- E grants access to an individual attached proof for an identified reader.
CREATE TABLE ldc_finance_api.proof_reader (
    document_id uuid NOT NULL, person_id uuid NOT NULL, authority_reference text NOT NULL CHECK(trim(authority_reference)<>''),
    expires_at timestamptz NOT NULL, revoked_at timestamptz, PRIMARY KEY(document_id,person_id)
);
CREATE FUNCTION ldc_finance_api.cms_proof_upload(actor jsonb,aal text,classification text) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT aal='aal2' AND classification IN ('private','restricted') AND EXISTS (
        SELECT FROM jsonb_array_elements(actor->'grants') g
        WHERE (g->>'permission',g->>'operation',g->>'scope')=('finance.record','record','payment_receipt'))
$$;
CREATE FUNCTION ldc_finance_api.cms_document_read(actor jsonb,aal text,purpose text,parent uuid,asset uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT aal='aal2' AND CASE purpose
    WHEN 'finance_proof' THEN EXISTS (
        SELECT FROM ldc_finance.supporting_document d JOIN ldc_finance_api.proof_reader r ON r.document_id=d.supporting_document_id
        WHERE d.supporting_document_id=parent AND d.media_asset_id=asset AND d.evidence_standing='attached' AND r.person_id=(actor->>'person_id')::uuid
        AND r.expires_at>statement_timestamp() AND r.revoked_at IS NULL AND EXISTS (
            SELECT FROM jsonb_array_elements(actor->'grants') g WHERE (g->>'permission',g->>'operation',g->>'scope') IN
            (('finance.record','record','payment_receipt'),('finance.validate','validate','finance_decision'))))
    WHEN 'report_exports' THEN EXISTS (
        SELECT FROM ldc_finance.report_export e WHERE e.report_export_id=parent AND e.artifact_asset_id=asset
        AND e.outcome='available' AND ldc_finance_api.person_of(e.requester_actor_id)=(actor->>'person_id')::uuid
        AND EXISTS(SELECT FROM jsonb_array_elements(actor->'grants') g WHERE (g->>'permission',g->>'operation',g->>'scope')=
            ('finance.export','export','finance_report')))
    ELSE false END
$$;
GRANT EXECUTE ON FUNCTION ldc_finance_api.cms_document_read(jsonb,text,text,uuid,uuid),
    ldc_finance_api.cms_proof_upload(jsonb,text,text) TO ldc_content_owner;
CREATE TABLE ldc_finance_api.sponsorship_authorization (
    partner_id uuid NOT NULL, movement_id uuid NOT NULL, editor_person_id uuid NOT NULL, decision_reference text NOT NULL CHECK (trim(decision_reference)<>''),
    revoked_at timestamptz, PRIMARY KEY(partner_id,movement_id,editor_person_id)
);
CREATE FUNCTION ldc_finance_api.sponsorship_authorized(partner uuid,movement uuid,editor uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT EXISTS (SELECT FROM ldc_finance_api.sponsorship_authorization a
        JOIN ldc_finance.posting_decision d ON d.financial_movement_id=a.movement_id
        JOIN ldc_finance.ledger_posting p USING(posting_decision_id)
        WHERE a.partner_id=partner AND a.movement_id=movement AND a.editor_person_id=editor AND a.revoked_at IS NULL)
$$;
GRANT USAGE ON SCHEMA ldc_finance_api TO ldc_content_owner;
GRANT EXECUTE ON FUNCTION ldc_finance_api.sponsorship_authorized(uuid,uuid,uuid) TO ldc_content_owner;
RESET ROLE;
GRANT INSERT ON ldc_content.sponsorship_movement TO ldc_content_owner;
CREATE POLICY cms_sponsorship_link ON ldc_content.sponsorship_movement FOR INSERT TO ldc_content_owner WITH CHECK (true);

GRANT USAGE ON SCHEMA ldc_event,ldc_finance,ldc_comms TO ldc_service_owner;
GRANT SELECT (cover_asset_id) ON ldc_event.event TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_event.event FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (rendition_asset_id) ON ldc_event.event_certificate TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_event.event_certificate FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (media_asset_id) ON ldc_finance.supporting_document TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_finance.supporting_document FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (artifact_asset_id) ON ldc_finance.report_export TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_finance.report_export FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (media_asset_id,announcement_edition_id) ON ldc_comms.announcement_attachment TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_comms.announcement_attachment FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (announcement_edition_id,audience_kind) ON ldc_comms.audience_criterion TO ldc_service_owner;
CREATE POLICY cms_scope_lookup ON ldc_comms.audience_criterion FOR SELECT TO ldc_service_owner USING (true);
GRANT SELECT (privacy_request_id,media_asset_id) ON ldc_shared.privacy_request_asset TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_shared.privacy_request_asset FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (privacy_request_id,case_standing,request_kind,closed_at,account_owner_actor_id) ON ldc_shared.privacy_request TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_shared.privacy_request FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (privacy_disposition_id,retention_policy_edition_id,privacy_request_id,affected_scope,action,decided_at,applied_at,trigger_time,information_class,decision_basis,review_due) ON ldc_shared.privacy_disposition TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_shared.privacy_disposition FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (privacy_disposition_id,effective_from,released_at) ON ldc_shared.retention_hold TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_shared.retention_hold FOR SELECT TO ldc_service_owner USING(true);
GRANT SELECT (retention_policy_edition_id,purpose,information_class,disposition_rule,confirmed_at,authority_evidence) ON ldc_shared.retention_policy_edition TO ldc_service_owner;
CREATE POLICY cms_disposition_lookup ON ldc_shared.retention_policy_edition FOR SELECT TO ldc_service_owner USING(true);

GRANT UPDATE (applied_at,completion_evidence) ON ldc_shared.privacy_disposition TO ldc_service_owner;
CREATE POLICY cms_mark_applied ON ldc_shared.privacy_disposition FOR UPDATE TO ldc_service_owner
    USING (action='purge' AND applied_at IS NULL) WITH CHECK (action='purge' AND applied_at IS NOT NULL);
SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_synthetic_disposition(id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
    UPDATE ldc_shared.privacy_disposition SET applied_at=clock_timestamp(), completion_evidence='synthetic byte object disposed'
    WHERE privacy_disposition_id=id AND action='purge' AND applied_at IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='disposition_changed'; END IF;
END $$;
GRANT EXECUTE ON FUNCTION ldc_service.record_synthetic_disposition(uuid) TO ldc_content_owner;
CREATE FUNCTION ldc_service.cms_external_reference(asset uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT EXISTS(SELECT cover_asset_id FROM ldc_event.event WHERE cover_asset_id=asset UNION ALL
        SELECT rendition_asset_id FROM ldc_event.event_certificate WHERE rendition_asset_id=asset UNION ALL
        SELECT media_asset_id FROM ldc_finance.supporting_document WHERE media_asset_id=asset UNION ALL
        SELECT artifact_asset_id FROM ldc_finance.report_export WHERE artifact_asset_id=asset UNION ALL
        SELECT media_asset_id FROM ldc_comms.announcement_attachment WHERE media_asset_id=asset)
$$;
CREATE FUNCTION ldc_service.cms_attachment_uses(asset uuid) RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT announcement_edition_id FROM ldc_comms.announcement_attachment WHERE media_asset_id=asset
$$;
CREATE FUNCTION ldc_service.cms_attachment_visibility(edition uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT CASE WHEN EXISTS(SELECT FROM ldc_comms.audience_criterion WHERE announcement_edition_id=edition AND audience_kind='public')
        THEN 'public' ELSE 'restricted' END
$$;
GRANT EXECUTE ON FUNCTION ldc_service.cms_attachment_visibility(uuid) TO ldc_content_owner;
CREATE FUNCTION ldc_service.cms_disposition(asset uuid,asset_purpose text,supplier uuid) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT d.privacy_disposition_id FROM ldc_shared.privacy_disposition d
    JOIN ldc_shared.retention_policy_edition p USING(retention_policy_edition_id)
    WHERE d.affected_scope=asset::text AND d.action='purge' AND d.trigger_time<=statement_timestamp()
        AND (d.review_due IS NULL OR d.review_due>=current_date) AND d.decided_at<=statement_timestamp() AND d.applied_at IS NULL AND p.disposition_rule='purge'
        AND p.confirmed_at<=d.decided_at AND p.purpose=asset_purpose AND p.information_class=d.information_class
        AND trim(p.authority_evidence)<>'' AND trim(d.decision_basis)<>''
        AND NOT EXISTS (SELECT FROM ldc_shared.privacy_disposition later
            WHERE later.affected_scope=d.affected_scope AND later.decided_at>=d.decided_at
            AND later.decided_at<=statement_timestamp() AND later.privacy_disposition_id<>d.privacy_disposition_id)
        AND NOT EXISTS(SELECT FROM ldc_shared.retention_hold h JOIN ldc_shared.privacy_disposition hd USING(privacy_disposition_id)
            WHERE hd.affected_scope=asset::text AND h.effective_from<=statement_timestamp()
            AND (h.released_at IS NULL OR h.released_at>statement_timestamp()))
        AND NOT EXISTS(SELECT FROM ldc_shared.privacy_request_asset ra JOIN ldc_shared.privacy_request q USING(privacy_request_id)
            WHERE ra.media_asset_id=asset AND (q.closed_at IS NULL OR q.case_standing='policy_blocked'))
        AND NOT EXISTS(SELECT FROM ldc_shared.privacy_request q WHERE q.account_owner_actor_id=supplier
            AND q.request_kind='account_deletion' AND (q.closed_at IS NULL OR q.case_standing='policy_blocked'))
    ORDER BY d.decided_at DESC LIMIT 1
$$;
GRANT EXECUTE ON FUNCTION ldc_service.cms_disposition(uuid,text,uuid),ldc_service.cms_external_reference(uuid),
    ldc_service.cms_attachment_uses(uuid) TO ldc_content_owner;
RESET ROLE;
SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.finance_use(actor jsonb,aal text,purpose text,parent uuid,asset uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT purpose IN ('finance_proof','report_exports') AND parent IS NOT NULL AND EXISTS(
        SELECT FROM ldc_content.media_asset m JOIN ldc_content_api.synthetic_object o ON o.asset_id=m.media_asset_id
        WHERE m.media_asset_id=asset AND m.purpose=$3 AND m.classification<>'public' AND ldc_content_api.asset_is_usable(asset)
        AND ldc_content_api.subject_consent_valid(asset,NULL) AND ldc_finance_api.cms_document_read(actor,aal,$3,parent,asset))
$$;
CREATE TABLE ldc_content_api.cleanup_request (
    asset_id uuid PRIMARY KEY REFERENCES ldc_content.media_asset, requester uuid NOT NULL, correlation uuid NOT NULL,
    state text NOT NULL CHECK (state IN ('pending','blocked','completed')), requested_at timestamptz NOT NULL DEFAULT now()
);
CREATE FUNCTION ldc_content_api.disposition_for(asset uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE m ldc_content.media_asset%ROWTYPE; decision uuid;
BEGIN
    SELECT * INTO STRICT m FROM ldc_content.media_asset WHERE media_asset_id=asset FOR UPDATE;
    decision:=ldc_service.cms_disposition(asset,m.purpose,m.supplier_actor_id);
    IF decision IS NULL OR m.legal_hold OR m.soft_deleted_at IS NULL OR NOT EXISTS(SELECT FROM ldc_content_api.synthetic_object WHERE asset_id=asset)
        THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='cleanup_blocked'; END IF;
    IF ldc_service.cms_external_reference(asset) OR EXISTS(
        SELECT FROM ldc_content.profile_image_assignment WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.release_embed WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.album_placement WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content_api.placement_history WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.depiction WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.media_asset WHERE source_asset_id=asset UNION ALL
        SELECT FROM ldc_content.consent_asset_scope WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.consent_evidence WHERE media_asset_id=asset UNION ALL
        SELECT FROM ldc_content.publication_review WHERE reviewed_asset_id=asset OR replacement_asset_id=asset
    ) THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='asset_in_use'; END IF;
    RETURN decision;
END $$;

CREATE FUNCTION ldc_content_api.run_asset_cleanup() RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE work ldc_content_api.cleanup_request%ROWTYPE; decision uuid; asset uuid;
BEGIN
    SELECT * INTO work FROM ldc_content_api.cleanup_request WHERE state='pending'
        ORDER BY requested_at,asset_id LIMIT 1 FOR UPDATE SKIP LOCKED;
    IF NOT FOUND THEN RETURN false; END IF;
    asset:=work.asset_id;
    BEGIN
        decision:=ldc_content_api.disposition_for(asset);
    EXCEPTION WHEN insufficient_privilege OR serialization_failure THEN
        UPDATE ldc_content_api.cleanup_request SET state='blocked' WHERE asset_id=asset;
        PERFORM ldc_service.write_audit(work.requester,'cleanup','media_asset',asset,work.correlation,'blocked','disposition_recheck');
        RETURN true;
    END;
    DELETE FROM ldc_content_api.synthetic_object WHERE asset_id=asset;
    DELETE FROM ldc_content_api.media_ticket WHERE asset_id=asset;
    UPDATE ldc_content.media_asset SET purged_at=clock_timestamp(),retention_policy_ref=decision::text WHERE media_asset_id=asset;
    UPDATE ldc_content_api.cleanup_request SET state='completed' WHERE asset_id=asset;
    PERFORM ldc_service.record_synthetic_disposition(decision);
    PERFORM ldc_service.write_audit(work.requester,'cleanup','media_asset',asset,work.correlation,'purged','authorized_synthetic_disposition');
    RETURN true;
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.run_asset_cleanup() TO ldc_worker_runtime;
RESET ROLE;

SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.communication_asset_ok(asset uuid,is_public boolean) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT ldc_content_api.consent_for_use(asset,NULL,statement_timestamp(),CASE WHEN is_public THEN 'public' ELSE 'restricted' END)
        AND NOT EXISTS(SELECT FROM ldc_content_api.synthetic_object WHERE asset_id=asset AND NOT ldc_content_api.asset_is_usable(asset))
        AND NOT EXISTS(SELECT FROM ldc_content.publication_review WHERE reviewed_asset_id=asset
            AND affected_use='announcement' AND use_visibility=CASE WHEN is_public THEN 'public' ELSE 'restricted' END AND disposition IN ('pending','removed','replaced'))
$$;
CREATE FUNCTION ldc_content_api.communication_bytes(asset uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT ldc_content_api.object_bytes(asset) WHERE EXISTS(SELECT FROM ldc_content.media_asset WHERE media_asset_id=asset AND purpose='announcement')
$$;
GRANT USAGE ON SCHEMA ldc_content_api TO ldc_comms_owner;
GRANT EXECUTE ON FUNCTION ldc_content_api.communication_bytes(uuid),ldc_content_api.communication_asset_ok(uuid,boolean) TO ldc_comms_owner;
RESET ROLE;
SET LOCAL ROLE ldc_comms_owner;
CREATE OR REPLACE FUNCTION ldc_comms_api.is_asset_cleared(p_asset uuid, p_public boolean) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_content.media_asset m
        WHERE m.media_asset_id = p_asset
          AND m.purpose = 'announcement' AND ldc_content_api.communication_asset_ok(p_asset,p_public)
          AND m.media_kind IN ('image', 'pdf')
          AND m.approval_standing = 'approved'
          AND m.withdrawn_at IS NULL
          AND m.soft_deleted_at IS NULL
          AND m.purged_at IS NULL
          AND (
              NOT p_public
              OR (m.classification = 'public' AND m.clearance = 'public_cleared')
          )
    )
$$;
CREATE FUNCTION ldc_comms_api.attachment_bytes(identity jsonb,edition uuid,asset uuid,correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
    IF identity IS NULL THEN
        IF NOT coalesce((ldc_comms_api.public_announcement_detail(edition,'en')->'attachments') ? asset::text,false) THEN RETURN NULL; END IF;
    ELSE
        PERFORM ldc_comms_api.announcement_command(identity,'check_attachment',
            jsonb_build_object('edition_id',edition,'asset_id',asset),correlation);
    END IF;
    RETURN ldc_content_api.communication_bytes(asset);
END $$;
GRANT EXECUTE ON FUNCTION ldc_comms_api.attachment_bytes(jsonb,uuid,uuid,uuid) TO ldc_app_runtime;
RESET ROLE;

SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.open_withdrawal_reviews(grant_id uuid,withdrawal uuid,instant timestamptz) RETURNS void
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
        WHEN t.kind='profile' THEN (SELECT p.visibility FROM ldc_content.profile_image_assignment p WHERE p.profile_image_assignment_id=t.parent)
        ELSE r.visibility END AS visibility) scope
    WHERE a.purpose=g.authorized_purpose AND (g.publication_scope IS NULL OR g.publication_scope IN ('all',scope.visibility,t.rel::text))
      AND w.affected_scope IN ('all',g.authorized_purpose,t.id::text,t.original::text,t.rel::text,scope.visibility)
      AND (EXISTS(SELECT FROM ldc_content.consent_asset_scope s WHERE s.consent_grant_id=grant_id AND s.media_asset_id IN (t.original,t.id))
        OR EXISTS(SELECT FROM ldc_content.consent_release_scope s WHERE s.consent_grant_id=grant_id AND s.content_release_id=t.rel))
      AND NOT ldc_content_api.consent_for_use(t.id,t.rel,instant,scope.visibility,g.media_subject_id)
$$;
CREATE FUNCTION ldc_content_api.apply_review(id uuid,b jsonb,reviewer uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE r ldc_content.publication_review%ROWTYPE; replacement uuid:=(b->>'replacement_asset_id')::uuid;
 decision text:=b->>'disposition';
BEGIN
    SELECT * INTO r FROM ldc_content.publication_review WHERE publication_review_id=id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='not_found'; END IF;
    IF r.disposition<>'pending' THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
    IF decision NOT IN ('replaced','removed','retained_with_basis') OR (decision='replaced')<>(replacement IS NOT NULL)
       OR (decision='retained_with_basis' AND coalesce(trim(b->>'residual_exposure'),'')='') THEN
        RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
    IF decision='replaced' THEN
        IF r.affected_use NOT IN ('album','embed') OR NOT EXISTS (
            SELECT FROM ldc_content.media_asset m JOIN ldc_content.media_asset original ON original.media_asset_id=r.reviewed_asset_id
            JOIN ldc_content.content_release rel ON rel.content_release_id=r.content_release_id
            WHERE m.media_asset_id=replacement AND m.media_asset_id<>original.media_asset_id AND m.purpose=original.purpose
            AND (r.affected_use<>'album' OR m.media_kind='image') AND (rel.visibility<>'public' OR m.classification='public')
            AND ldc_content_api.asset_is_usable(replacement) AND ldc_content_api.subject_consent_valid(replacement,r.content_release_id)
        ) THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        IF r.affected_use='album' THEN
            INSERT INTO ldc_content_api.placement_history SELECT p.*,clock_timestamp(),reviewer FROM ldc_content.album_placement p WHERE p.album_placement_id=r.parent_use_id;
            UPDATE ldc_content.album_placement SET media_asset_id=replacement WHERE album_placement_id=r.parent_use_id AND media_asset_id=r.reviewed_asset_id;
        ELSE
            UPDATE ldc_content.release_embed SET media_asset_id=replacement WHERE content_release_id=r.content_release_id AND media_asset_id=r.reviewed_asset_id;
        END IF;
        IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict'; END IF;
    END IF;
    -- The original asset, parent and action stay on the review. Removed uses are suppressed at each read.
END $$;
RESET ROLE;


SET LOCAL ROLE ldc_content_owner;
-- Inventory is a handoff to Shared. A case alone never authorizes a disposition.
CREATE FUNCTION ldc_content_api.account_assets(owner_actor uuid) RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    WITH RECURSIVE owner_person AS (
        SELECT person_id FROM ldc_shared.historical_actor WHERE historical_actor_id=owner_actor
    ), direct(id) AS (
        SELECT media_asset_id FROM ldc_content.media_asset WHERE supplier_actor_id=owner_actor
        UNION SELECT media_asset_id FROM ldc_content.profile_image_assignment JOIN owner_person USING(person_id)
        UNION SELECT d.media_asset_id FROM ldc_content.depiction d JOIN ldc_content.media_subject s USING(media_subject_id)
            JOIN owner_person ON owner_person.person_id=s.person_id
    ), affected(id) AS (
        SELECT id FROM direct UNION SELECT m.media_asset_id FROM ldc_content.media_asset m JOIN affected ON affected.id=m.source_asset_id
    )
    SELECT id FROM affected
$$;
GRANT USAGE ON SCHEMA ldc_content_api TO ldc_service_owner;
GRANT EXECUTE ON FUNCTION ldc_content_api.account_assets(uuid) TO ldc_service_owner;
RESET ROLE;
GRANT INSERT (privacy_request_id,media_asset_id) ON ldc_shared.privacy_request_asset TO ldc_service_owner;
CREATE POLICY cms_deletion_inventory ON ldc_shared.privacy_request_asset FOR INSERT TO ldc_service_owner WITH CHECK (true);
SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.catalog_deletion_assets() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
    IF TG_TABLE_SCHEMA='ldc_shared' THEN
        INSERT INTO ldc_shared.privacy_request_asset(privacy_request_id,media_asset_id)
        SELECT NEW.privacy_request_id,asset FROM ldc_content_api.account_assets(NEW.account_owner_actor_id) asset
        ON CONFLICT DO NOTHING;
    ELSE
        INSERT INTO ldc_shared.privacy_request_asset(privacy_request_id,media_asset_id)
        SELECT q.privacy_request_id,asset FROM ldc_shared.privacy_request q
        CROSS JOIN LATERAL ldc_content_api.account_assets(q.account_owner_actor_id) asset
        WHERE q.request_kind='account_deletion' AND q.closed_at IS NULL
        ON CONFLICT DO NOTHING;
    END IF;
    RETURN NULL;
END $$;
INSERT INTO ldc_shared.privacy_request_asset(privacy_request_id,media_asset_id)
SELECT q.privacy_request_id,asset FROM ldc_shared.privacy_request q
CROSS JOIN LATERAL ldc_content_api.account_assets(q.account_owner_actor_id) asset
WHERE q.request_kind='account_deletion' AND q.closed_at IS NULL ON CONFLICT DO NOTHING;
RESET ROLE;
CREATE TRIGGER cms_catalog_deletion AFTER INSERT OR UPDATE OF case_standing ON ldc_shared.privacy_request
FOR EACH ROW WHEN (NEW.request_kind='account_deletion' AND NEW.closed_at IS NULL)
EXECUTE FUNCTION ldc_service.catalog_deletion_assets();
CREATE TRIGGER cms_catalog_uploaded_asset AFTER INSERT ON ldc_content.media_asset
FOR EACH ROW EXECUTE FUNCTION ldc_service.catalog_deletion_assets();
CREATE TRIGGER cms_catalog_depiction AFTER INSERT ON ldc_content.depiction
FOR EACH ROW EXECUTE FUNCTION ldc_service.catalog_deletion_assets();
CREATE TRIGGER cms_catalog_assignment AFTER INSERT ON ldc_content.profile_image_assignment
FOR EACH ROW EXECUTE FUNCTION ldc_service.catalog_deletion_assets();

SET LOCAL ROLE ldc_content_owner;
CREATE FUNCTION ldc_content_api.album_wording(rel uuid, lang text) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT jsonb_build_object('title',rev.title,'summary',rev.summary,'language',l.language_code,
        'direction',ldc_content_api.language_direction(l.language_code::text),'release_id',rel)
    FROM ldc_content.content_release r JOIN ldc_content.release_wording w USING(content_release_id)
    JOIN ldc_content.content_revision rev USING(content_revision_id)
    JOIN ldc_content.content_locale l ON l.content_locale_id=rev.content_locale_id AND l.content_item_id=r.content_item_id
    WHERE r.content_release_id=rel AND l.language_code::text IN ('en','fr','ar')
    ORDER BY array_position(ARRAY[lang,'en','fr','ar'],l.language_code::text),rev.content_revision_id LIMIT 1
$$;
CREATE FUNCTION ldc_content_api.localized_album(identity jsonb,rel uuid,lang text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
    SELECT ldc_content_api.album_read(identity,rel) || coalesce(ldc_content_api.album_wording(rel,lang),'{}')
$$;
CREATE FUNCTION ldc_content_api.album_index(identity jsonb,lang text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE person uuid:=(ldc_content_api.resolve_verified_actor(identity,'album.index')->>'person_id')::uuid;
BEGIN
    RETURN ldc_content_api.public_catalog('album',lang) || coalesce((SELECT jsonb_agg(
        wording || jsonb_build_object('cover_asset_id',ldc_content_api.album_cover(r.content_release_id)) ORDER BY r.published_at DESC)
        FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
        CROSS JOIN LATERAL ldc_content_api.album_wording(r.content_release_id,lang) wording
        WHERE i.content_kind='album' AND r.visibility<>'public' AND r.stage='published' AND r.archived_at IS NULL
        AND r.published_at<=statement_timestamp() AND wording IS NOT NULL AND EXISTS(
            SELECT FROM ldc_content.album_access_grant g WHERE g.content_release_id=r.content_release_id AND g.person_id=person
            AND g.revoked_at IS NULL AND g.starts_at<=statement_timestamp() AND (g.ends_at IS NULL OR g.ends_at>statement_timestamp()))),'[]');
END $$;
GRANT EXECUTE ON FUNCTION ldc_content_api.localized_album(jsonb,uuid,text),ldc_content_api.album_index(jsonb,text) TO ldc_app_runtime;
RESET ROLE;
