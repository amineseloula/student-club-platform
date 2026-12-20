-- Task 013A.6. Share current account and role predicates without exposing the identity directory.
SET LOCAL search_path = pg_catalog;

CREATE ROLE ldc_announcement_audience_reader NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS;
GRANT USAGE ON SCHEMA ldc_access TO ldc_announcement_audience_reader;

SET LOCAL ROLE ldc_actor_reader;
CREATE FUNCTION ldc_access.active_institutional_accounts_v1(p_issuer text, p_at timestamptz)
RETURNS TABLE (person_id uuid, external_subject text, institutional_email text)
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT a.person_id, a.external_subject, lower(a.institutional_email COLLATE "C")
    FROM ldc_identity.account_identity a JOIN ldc_access.identity_trust t ON t.issuer = a.provider_namespace
    WHERE a.provider_namespace = p_issuer AND a.person_id IS NOT NULL AND a.access_standing = 'active'
      AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= p_at
      AND a.external_subject COLLATE "C" ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      AND a.external_subject <> '00000000-0000-0000-0000-000000000000'
      AND lower(a.institutional_email COLLATE "C") ~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]{1,64}@estin[.]dz$'
$$;
REVOKE ALL ON FUNCTION ldc_access.active_institutional_accounts_v1(text, timestamptz) FROM PUBLIC;

CREATE FUNCTION ldc_access.effective_identity_grants_v1(
    p_person uuid, p_issuer text, p_at timestamptz, p_verified boolean, p_active_term uuid
) RETURNS TABLE (role text, privileged boolean, permission text, operation text, scope text)
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT DISTINCT r.role_designation, r.privileged, p.permission_designation, p.permitted_operation, p.resource_scope
    FROM ldc_identity.role_grant g JOIN ldc_identity.role r ON r.role_designation = g.role_id
    LEFT JOIN ldc_identity.role_permission rp ON rp.role_designation = r.role_designation
         AND rp.effective_from <= p_at AND (rp.effective_until IS NULL OR p_at < rp.effective_until)
    LEFT JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
    LEFT JOIN ldc_shared.historical_actor h ON h.historical_actor_id = g.grantor_actor_id
    WHERE p_verified AND g.person_id = p_person AND g.granted_at <= p_at AND g.starts_at <= p_at
      AND g.revoked_at IS NULL AND (g.ends_at IS NULL OR p_at < g.ends_at)
      AND (g.issuing_mandate_id IS NULL OR ldc_identity_api.governance_fixture_enabled(p_issuer) IS TRUE)
      AND (g.role_id NOT IN ('fixture_lifecycle_operator', 'fixture_privacy_reviewer')
           OR ldc_identity_api.account_lifecycle_fixture_enabled(p_issuer) IS TRUE)
      AND (
          (g.issuing_mandate_id IS NULL AND NOT r.privileged AND r.role_designation <> 'president')
          OR (p_active_term IS NOT NULL AND EXISTS (
              SELECT 1 FROM ldc_identity_api.current_presidency(p_issuer, p_at) m WHERE
                 (r.role_designation = 'president' AND m.role_grant_id = g.role_grant_id AND r.privileged)
                 OR (r.role_designation <> 'president' AND m.person_id = h.person_id AND g.granted_at >= m.term_start
                     AND (g.issuing_mandate_id = m.mandate_id OR (g.issuing_mandate_id IS NULL AND r.privileged)))
          ))
      )
$$;
REVOKE ALL ON FUNCTION ldc_access.effective_identity_grants_v1(uuid, text, timestamptz, boolean, uuid) FROM PUBLIC;

CREATE FUNCTION ldc_access.institutional_account_available_v1(p_issuer text, p_person uuid,
    p_at timestamptz DEFAULT statement_timestamp()) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT EXISTS (SELECT 1 FROM ldc_access.active_institutional_accounts_v1(p_issuer, p_at) a
                   WHERE a.person_id = p_person)
$$;
REVOKE ALL ON FUNCTION ldc_access.institutional_account_available_v1(text, uuid, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_access.institutional_account_available_v1(text, uuid, timestamptz)
    TO ldc_identity_owner, ldc_service_owner;

-- C can recheck an opaque candidate resolved by B without learning the mailbox or event grounds.
CREATE FUNCTION ldc_access.announcement_recipient_available_v1(p_candidate uuid) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer constant text := 'https://auth.fixture.invalid/auth/v1';
BEGIN
    IF ldc_identity_api.governance_fixture_enabled(issuer) IS NOT TRUE THEN
        RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'Synthetic identity audience is unavailable';
    END IF;
    RETURN ldc_access.institutional_account_available_v1(issuer, p_candidate);
END;
$$;
REVOKE ALL ON FUNCTION ldc_access.announcement_recipient_available_v1(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_access.announcement_recipient_available_v1(uuid) TO ldc_announcement_audience_reader;

-- C must call this through its authorized release or original-criterion recheck. No runtime receives this grant.
CREATE FUNCTION ldc_access.announcement_identity_matches_v1(
    p_verified boolean, p_active_member boolean, p_roles text[], p_candidate uuid DEFAULT NULL
) RETURNS TABLE (person_id uuid, verified_match boolean, active_member_match boolean, role_matches text[])
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer constant text := 'https://auth.fixture.invalid/auth/v1';
DECLARE instant timestamptz := statement_timestamp();
BEGIN
    IF ldc_identity_api.governance_fixture_enabled(issuer) IS NOT TRUE THEN
        RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'Synthetic identity audience is unavailable';
    END IF;
    IF p_verified IS NULL OR p_active_member IS NULL OR p_roles IS NULL OR cardinality(p_roles) > 32
       OR (NOT p_verified AND NOT p_active_member AND cardinality(p_roles) = 0)
       OR EXISTS (SELECT 1 FROM unnest(p_roles) selected(role_id) WHERE NOT EXISTS (
           SELECT 1 FROM ldc_identity.role r WHERE r.role_designation = selected.role_id
       )) THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Invalid identity audience criteria';
    END IF;

    RETURN QUERY
    WITH people AS (
        SELECT DISTINCT a.person_id FROM ldc_access.active_institutional_accounts_v1(issuer, instant) a
        WHERE p_candidate IS NULL OR a.person_id = p_candidate
    ), students AS (
        SELECT people.person_id, s.student_identity_id,
            ldc_identity_api.verified_request_at(s.student_identity_id, instant) IS NOT NULL AS verified
        FROM people JOIN ldc_identity.student_identity s USING (person_id)
    ), matches AS (
        SELECT s.person_id, p_verified AND s.verified AS verified_match,
            p_active_member AND term.annual_id IS NOT NULL AS active_member_match,
            ARRAY(SELECT DISTINCT g.role FROM ldc_access.effective_identity_grants_v1(
                      s.person_id, issuer, instant, s.verified, term.annual_id) g
                  WHERE g.role = ANY (p_roles) ORDER BY g.role) AS role_matches
        FROM students s LEFT JOIN LATERAL (
            SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END AS annual_id
            FROM ldc_identity_api.effective_annual_terms(instant) t WHERE t.student_identity_id = s.student_identity_id
        ) term ON true
    )
    SELECT m.person_id, m.verified_match, m.active_member_match, m.role_matches FROM matches m
    WHERE m.verified_match OR m.active_member_match OR cardinality(m.role_matches) > 0 ORDER BY m.person_id;
END;
$$;
REVOKE ALL ON FUNCTION ldc_access.announcement_identity_matches_v1(boolean, boolean, text[], uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_access.announcement_identity_matches_v1(boolean, boolean, text[], uuid)
    TO ldc_announcement_audience_reader;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;
CREATE OR REPLACE FUNCTION ldc_identity_api.governance_eligible_term(p_person uuid, p_issuer text, p_at timestamptz)
RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
    FROM ldc_identity.student_identity s
    JOIN ldc_identity_api.effective_annual_terms(p_at) t USING (student_identity_id)
    WHERE s.person_id = p_person AND ldc_identity_api.verified_request_at(s.student_identity_id, p_at) IS NOT NULL
      AND ldc_access.institutional_account_available_v1(p_issuer, p_person, p_at)
$$;
RESET ROLE;

-- Existing synthetic delivery intersects its own notice rules with A's live account test.
SET LOCAL ROLE ldc_service_owner;
CREATE OR REPLACE FUNCTION ldc_service.eligible_notification(p_delivery uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT n.recipient_snapshot_id IS NULL
       AND ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', n.person_id)
       AND (t.essential OR COALESCE((
           SELECT np.optional_delivery_enabled FROM ldc_comms.notification_preference np
           WHERE np.person_id=n.person_id AND np.channel=d.channel AND np.template_edition_id=n.template_edition_id
             AND np.changed_at<=statement_timestamp()
           ORDER BY changed_at DESC, optional_delivery_enabled, notification_preference_id LIMIT 1
       ),false))
    FROM ldc_comms.notification_delivery d JOIN ldc_comms.notification n ON n.notification_id=d.notification_id
    JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id=n.template_edition_id
    WHERE d.notification_delivery_id=p_delivery AND t.purpose IN ('synthetic.optional.v1','synthetic.mandatory.v1')
$$;
RESET ROLE;

-- Keep the signed boundary and Package E's coverage contract. Reuse the private identity predicates.
SET LOCAL ROLE ldc_actor_reader;
CREATE OR REPLACE FUNCTION ldc_access.current_actor(
    p_issuer text, p_subject uuid, p_email text, p_epoch bigint, p_proof text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $actor$
DECLARE
    signing_key bytea;
    descriptor text;
    instant timestamptz := clock_timestamp();
    stamp bigint := floor(extract(epoch FROM statement_timestamp()))::bigint;
    coverage_contract regprocedure := to_regprocedure('ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz)');
BEGIN
    IF p_subject IS NULL OR p_email IS NULL OR length(p_email) > 73
       OR p_email COLLATE "C" !~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]+@estin[.]dz$'
       OR p_epoch IS NULL OR p_epoch < stamp - 10 OR p_epoch > stamp + 2
       OR p_proof IS NULL OR p_proof !~ '^[0-9a-f]{64}$' THEN
        RETURN NULL;
    END IF;

    SELECT proof_key INTO signing_key FROM ldc_access.identity_trust WHERE issuer = p_issuer;
    IF NOT FOUND THEN RETURN NULL; END IF;
    descriptor := concat_ws(E'\n', 'ldc-identity-v1', p_issuer, p_subject::text, p_email,
                           pg_backend_pid()::text, pg_current_xact_id()::text, p_epoch::text);
    -- Hash both fixed-length MACs before comparison to avoid a useful MAC prefix oracle.
    IF sha256(extensions.hmac(convert_to(descriptor, 'UTF8'), signing_key, 'sha256'))
       IS DISTINCT FROM sha256(decode(p_proof, 'hex')) THEN
        RETURN NULL;
    END IF;

    RETURN (
      WITH attached AS (
        SELECT a.person_id, s.student_identity_id, m.membership_identity_id
        FROM ldc_access.active_institutional_accounts_v1(p_issuer, instant) a
        LEFT JOIN ldc_identity.student_identity s ON s.person_id = a.person_id
        LEFT JOIN ldc_identity.membership_identity m ON m.student_identity_id = s.student_identity_id
        WHERE a.external_subject = p_subject::text AND a.institutional_email = p_email
      ), review_evidence AS (
        SELECT a.student_identity_id, ldc_identity_api.verified_request_at(a.student_identity_id, instant) IS NOT NULL AS verified
        FROM ldc_identity.student_identity a
        WHERE a.person_id IN (SELECT person_id FROM attached)
      ), student AS (
        SELECT a.*, COALESCE(e.verified, false) AS verified
        FROM attached a LEFT JOIN review_evidence e ON e.student_identity_id = a.student_identity_id
      ), effective_terms AS (
        SELECT * FROM ldc_identity_api.effective_annual_terms(instant)
      ), status AS (
        SELECT s.*, (
          SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
          FROM effective_terms t WHERE t.student_identity_id = s.student_identity_id
        ) AS annual_id
        FROM student s
      ), grants AS (
        SELECT g.* FROM status s
        CROSS JOIN LATERAL ldc_access.effective_identity_grants_v1(s.person_id, p_issuer, instant, s.verified, s.annual_id) g
      ), debt AS (
        SELECT o.financial_obligation_id, o.assessed_amount, s.person_id
        FROM status s JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = s.annual_id
        JOIN effective_terms t ON t.annual_membership_id = s.annual_id AND t.finance_assessment_id IS NULL
        WHERE coverage_contract IS NULL AND to_regnamespace('ldc_finance_api') IS NULL
          AND o.assessed_at <= instant
      ), dues AS (
        SELECT CASE
          WHEN (SELECT count(*) FROM debt) <> 1 THEN NULL
          WHEN EXISTS (SELECT 1 FROM ldc_finance.refund_review r JOIN debt d ON d.financial_obligation_id = r.obligation_id)
            OR EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a JOIN debt d ON d.financial_obligation_id = a.obligation_id
                       WHERE a.adjusted_allocation_id IS NOT NULL) THEN NULL
          ELSE d.assessed_amount <=
             COALESCE((
               SELECT sum(a.allocated_amount::numeric)
               FROM ldc_finance.payment_allocation a
               JOIN ldc_finance.payment_receipt r ON r.payment_receipt_id = a.payment_receipt_id
               WHERE a.obligation_id = d.financial_obligation_id AND r.payer_person_id = d.person_id
                 AND a.allocation_standing = 'effective' AND a.assigned_at <= instant
                 AND (SELECT sum(part.allocated_amount::numeric) FROM ldc_finance.payment_allocation part
                      WHERE part.payment_receipt_id = r.payment_receipt_id AND part.assigned_at <= instant
                        AND part.allocation_standing = 'effective') <= r.received_amount
                 AND NOT EXISTS (
                     SELECT 1 FROM ldc_finance.payment_allocation corrected
                     WHERE corrected.adjusted_allocation_id = a.payment_allocation_id
                        OR (corrected.payment_receipt_id = r.payment_receipt_id AND corrected.adjusted_allocation_id IS NOT NULL)
                 )
                 AND (SELECT v.finding = 'verified' AND EXISTS (
                        SELECT 1 FROM ldc_finance.verification_allocation v_a
                        WHERE v_a.payment_verification_id = v.payment_verification_id AND
                          v_a.payment_allocation_id = a.payment_allocation_id
                      ) FROM ldc_finance.payment_verification v
                      WHERE v.payment_receipt_id = r.payment_receipt_id
                        AND v.checked_at >= a.assigned_at AND v.checked_at <= instant
                      ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1)
             ), 0)
             + COALESCE((
               SELECT sum(p.proposed_relief::numeric) FROM ldc_finance.waiver_proposal p
               JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
               JOIN ldc_shared.historical_actor maker ON maker.historical_actor_id = p.proposer_actor_id
               JOIN ldc_shared.historical_actor checker ON checker.historical_actor_id = w.decision_actor_id
               WHERE p.obligation_id = d.financial_obligation_id AND w.decision = 'approved'
                 AND p.proposed_at <= w.decision_time AND w.decision_time <= instant
                 AND maker.person_id <> checker.person_id
             ), 0)
          END AS satisfied
        FROM debt d LIMIT 1
      )
      SELECT jsonb_build_object(
         'person_id', s.person_id, 'student_verified', s.verified, 'evaluated_at', instant,
         'annual_membership_id', s.annual_id,
         'student_identity_id', CASE WHEN s.verified THEN s.student_identity_id END,
         'club_identity', s.membership_identity_id IS NOT NULL,
         'active_membership', s.annual_id IS NOT NULL, 'dues_satisfied', CASE
           WHEN coverage_contract IS NOT NULL AND t.annual_membership_id IS NOT NULL THEN ldc_access.read_membership_coverage(
               coverage_contract, t.annual_membership_id, s.person_id, t.academic_year_id, t.finance_assessment_id, instant)
           ELSE (SELECT satisfied FROM dues) END,
         'grants', COALESCE((SELECT jsonb_agg(to_jsonb(g) ORDER BY g.role, g.permission) FROM grants g), '[]'::jsonb)
      )
      FROM status s LEFT JOIN effective_terms t ON t.annual_membership_id = s.annual_id
    );
END;
$actor$;
RESET ROLE;
