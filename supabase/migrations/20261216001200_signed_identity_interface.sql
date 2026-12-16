-- Task 008/009. The caller can execute one signed, transaction-bound identity query.
-- The platform-provided pgcrypto extension must be available in the extensions schema.
SET LOCAL search_path = pg_catalog;

DO $prerequisite$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_extension e JOIN pg_namespace n ON e.extnamespace = n.oid
        WHERE e.extname = 'pgcrypto' AND n.nspname = 'extensions'
    ) OR to_regprocedure('extensions.hmac(bytea,bytea,text)') IS NULL THEN
        RAISE EXCEPTION 'Task 008/009 requires the reviewed extensions.pgcrypto prerequisite';
    END IF;
END;
$prerequisite$;

CREATE ROLE ldc_actor_reader NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_actor_reader TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_access AUTHORIZATION ldc_actor_reader;
REVOKE ALL ON SCHEMA ldc_access FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime;
GRANT USAGE ON SCHEMA ldc_access TO ldc_app_runtime;
GRANT USAGE ON SCHEMA ldc_identity, ldc_finance, ldc_shared, extensions TO ldc_actor_reader;

GRANT SELECT (person_id, institutional_email, mailbox_confirmed_at, access_standing, revoked_at, provider_namespace, external_subject) ON ldc_identity.account_identity TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.account_identity
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (student_identity_id, person_id) ON ldc_identity.student_identity TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.student_identity
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (verification_request_id, student_identity_id, withdrawn_at) ON ldc_identity.verification_request TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.verification_request
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (verification_request_id, finding, decided_at) ON ldc_identity.verification_decision TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.verification_decision
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (verification_request_id, academic_identifier_assignment_id) ON ldc_identity.verification_assignment TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.verification_assignment
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (academic_identifier_assignment_id, student_identity_id, valid_from, valid_until) ON ldc_identity.academic_identifier_assignment TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.academic_identifier_assignment
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (membership_identity_id, student_identity_id) ON ldc_identity.membership_identity TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.membership_identity
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (annual_membership_id, membership_decision_id, membership_identity_id, effective_from, effective_until) ON ldc_identity.annual_membership TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.annual_membership
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (membership_request_id, student_identity_id, academic_year_id, withdrawn_at) ON ldc_identity.membership_request TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.membership_request
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (membership_decision_id, membership_request_id, decision_time, outcome) ON ldc_identity.membership_decision TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.membership_decision
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (academic_year_id, starts_on, ends_on) ON ldc_identity.academic_year TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.academic_year
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (role_grant_id, person_id, role_id, granted_at, starts_at, ends_at, revoked_at, grantor_actor_id) ON ldc_identity.role_grant TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.role_grant
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (role_grant_id, mandate_standing, term_start, term_end, actual_end) ON ldc_identity.presidential_mandate TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.presidential_mandate
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (role_designation, privileged) ON ldc_identity.role TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.role
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (role_designation, permission_designation, effective_from, effective_until) ON ldc_identity.role_permission TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.role_permission
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (permission_designation, permitted_operation, resource_scope) ON ldc_identity.permission TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_identity.permission
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_shared.historical_actor
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (financial_obligation_id, assessed_amount, assessed_at, annual_membership_id) ON ldc_finance.financial_obligation TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.financial_obligation
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (payment_receipt_id, payer_person_id, received_amount) ON ldc_finance.payment_receipt TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.payment_receipt
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (payment_allocation_id, payment_receipt_id, obligation_id, assigned_at, allocated_amount, allocation_standing, adjusted_allocation_id) ON ldc_finance.payment_allocation TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.payment_allocation
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (payment_verification_id, payment_receipt_id, checked_at, finding) ON ldc_finance.payment_verification TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.payment_verification
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (payment_verification_id, payment_allocation_id) ON ldc_finance.verification_allocation TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.verification_allocation
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (waiver_proposal_id, obligation_id, proposed_at, proposed_relief, proposer_actor_id) ON ldc_finance.waiver_proposal TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.waiver_proposal
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (waiver_proposal_id, decision, decision_time, decision_actor_id) ON ldc_finance.waiver_decision TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.waiver_decision
    FOR SELECT TO ldc_actor_reader USING (true);

GRANT SELECT (obligation_id) ON ldc_finance.refund_review TO ldc_actor_reader;
CREATE POLICY ldc_actor_reader_select ON ldc_finance.refund_review
    FOR SELECT TO ldc_actor_reader USING (true);

SET LOCAL ROLE ldc_actor_reader;

CREATE TABLE ldc_access.identity_trust (
    singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
    issuer text NOT NULL CHECK (length(issuer) BETWEEN 1 AND 256),
    proof_key bytea NOT NULL CHECK (octet_length(proof_key) = 32)
);
ALTER TABLE ldc_access.identity_trust ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE ldc_access.identity_trust FROM PUBLIC, anon, authenticated,
    service_role, ldc_app_runtime, ldc_worker_runtime;

CREATE FUNCTION ldc_access.current_actor(
    p_issuer text, p_subject uuid, p_email text, p_epoch bigint, p_proof text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $actor$
DECLARE
    signing_key bytea;
    descriptor text;
    instant timestamptz := statement_timestamp();
    today date := (instant AT TIME ZONE 'Africa/Algiers')::date;
    stamp bigint := floor(extract(epoch FROM instant))::bigint;
BEGIN
    IF p_subject IS NULL OR p_email IS NULL OR length(p_email) > 73
       OR p_email !~ '^[a-z0-9.!#$%&''*+/=?^_{|}~-]+@estin[.]dz$'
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
      WITH effective_grants AS (
        SELECT g.role_grant_id, g.person_id, g.role_id, g.granted_at, g.grantor_actor_id
        FROM ldc_identity.role_grant g
        WHERE g.granted_at <= instant AND g.starts_at <= instant AND g.revoked_at IS NULL
          AND (g.ends_at IS NULL OR instant < g.ends_at)
      ), attached AS (
        SELECT a.person_id, s.student_identity_id, m.membership_identity_id
        FROM ldc_identity.account_identity a
        LEFT JOIN ldc_identity.student_identity s ON s.person_id = a.person_id
        LEFT JOIN ldc_identity.membership_identity m ON m.student_identity_id = s.student_identity_id
        WHERE a.provider_namespace = p_issuer AND a.external_subject = p_subject::text
          AND a.person_id IS NOT NULL AND lower(a.institutional_email) = p_email
          AND a.mailbox_confirmed_at <= instant AND a.access_standing = 'active' AND a.revoked_at IS NULL
      ), review_evidence AS (
        SELECT a.student_identity_id, COALESCE((
            SELECT d.finding = 'verified' AND q.withdrawn_at IS NULL
              AND (SELECT count(*) FROM ldc_identity.academic_identifier_assignment i
                   WHERE i.student_identity_id = a.student_identity_id AND i.valid_from <= instant
                     AND (i.valid_until IS NULL OR i.valid_until > instant)) = 1
              AND EXISTS (
                  SELECT 1 FROM ldc_identity.verification_assignment link
                  JOIN ldc_identity.academic_identifier_assignment i ON i.academic_identifier_assignment_id =
                    link.academic_identifier_assignment_id
                  WHERE link.verification_request_id = q.verification_request_id
                    AND i.student_identity_id = a.student_identity_id AND i.valid_from <= instant
                    AND (i.valid_until IS NULL OR i.valid_until > instant)
              )
            FROM ldc_identity.verification_request q
            JOIN ldc_identity.verification_decision d ON d.verification_request_id = q.verification_request_id
            WHERE q.student_identity_id = a.student_identity_id AND d.decided_at <= instant
            -- A simultaneous contradictory decision cannot grant access.
            ORDER BY d.decided_at DESC, (d.finding = 'verified' AND q.withdrawn_at IS NULL), q.verification_request_id
            LIMIT 1
        ), false) AS verified
        FROM ldc_identity.student_identity a
        WHERE a.person_id IN (SELECT person_id FROM attached)
           OR a.person_id IN (SELECT person_id FROM effective_grants WHERE role_id = 'president')
      ), student AS (
        SELECT a.*, COALESCE(e.verified, false) AS verified
        FROM attached a LEFT JOIN review_evidence e ON e.student_identity_id = a.student_identity_id
      ), effective_terms AS (
        SELECT m.annual_membership_id, i.student_identity_id
        FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = m.membership_identity_id
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
             AND q.student_identity_id = i.student_identity_id
        JOIN ldc_identity.academic_year y ON y.academic_year_id = q.academic_year_id
        WHERE m.effective_from <= today AND today < m.effective_until
          AND y.starts_on <= today AND today < y.ends_on AND d.decision_time <= instant
          AND d.outcome = 'approved' AND q.withdrawn_at IS NULL
      ), status AS (
        SELECT s.*, (
          SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
          FROM effective_terms t WHERE t.student_identity_id = s.student_identity_id
        ) AS annual_id
        FROM student s
      ), mandates AS (
        SELECT g.person_id, g.role_grant_id, m.term_start
        FROM ldc_identity.presidential_mandate m
        JOIN effective_grants g ON g.role_grant_id = m.role_grant_id AND g.role_id = 'president'
        JOIN ldc_identity.student_identity ms ON ms.person_id = g.person_id
        JOIN review_evidence e ON e.student_identity_id = ms.student_identity_id AND e.verified
        WHERE m.mandate_standing = 'effective' AND m.actual_end IS NULL
          AND m.term_start <= instant AND instant < m.term_end
          AND 1 = (SELECT count(*) FROM effective_terms t WHERE t.student_identity_id = ms.student_identity_id)
          AND EXISTS (
              SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id = g.person_id
              AND a.access_standing = 'active' AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= instant
              AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL
              AND lower(a.institutional_email) ~ '@estin[.]dz$'
          )
      ), live_mandate AS (
        SELECT * FROM mandates WHERE (SELECT count(*) FROM mandates) = 1
      ), grants AS (
        SELECT DISTINCT r.role_designation AS role, r.privileged, p.permission_designation AS permission,
               p.permitted_operation AS operation, p.resource_scope AS scope
        FROM status s
        JOIN effective_grants g ON g.person_id = s.person_id
        JOIN ldc_identity.role r ON r.role_designation = g.role_id
        LEFT JOIN ldc_identity.role_permission rp ON rp.role_designation = r.role_designation
             AND rp.effective_from <= instant AND (rp.effective_until IS NULL OR instant < rp.effective_until)
        LEFT JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
        LEFT JOIN ldc_shared.historical_actor h ON h.historical_actor_id = g.grantor_actor_id
        WHERE s.verified AND (
          (NOT r.privileged AND r.role_designation <> 'president')
          OR (s.annual_id IS NOT NULL AND EXISTS (
             SELECT 1 FROM live_mandate m WHERE
               (r.role_designation = 'president' AND m.role_grant_id = g.role_grant_id AND r.privileged)
               OR (r.role_designation <> 'president' AND m.person_id = h.person_id AND g.granted_at >= m.term_start)
          ))
        )
      ), debt AS (
        SELECT o.financial_obligation_id, o.assessed_amount, s.person_id
        FROM status s JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = s.annual_id
        WHERE o.assessed_at <= instant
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
         'person_id', s.person_id, 'student_verified', s.verified,
         'club_identity', s.membership_identity_id IS NOT NULL,
         'active_membership', s.annual_id IS NOT NULL, 'dues_satisfied', (SELECT satisfied FROM dues),
         'grants', COALESCE((SELECT jsonb_agg(to_jsonb(g) ORDER BY g.role, g.permission) FROM grants g), '[]'::jsonb)
      )
      FROM status s
    );
END;
$actor$;

REVOKE ALL ON FUNCTION ldc_access.current_actor(text, uuid, text, bigint, text)
    FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime;
GRANT EXECUTE ON FUNCTION ldc_access.current_actor(text, uuid, text, bigint, text) TO ldc_app_runtime;
RESET ROLE;
