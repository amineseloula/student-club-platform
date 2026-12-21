-- Package A enrollment, club identity and protected read corrections.
SET LOCAL search_path = pg_catalog;

CREATE TABLE ldc_identity.enrollment_identifier_claim (
    account_identity_id uuid PRIMARY KEY REFERENCES ldc_identity.account_identity,
    submitted_identifier text NOT NULL CHECK (length(submitted_identifier) BETWEEN 1 AND 120),
    identifier_rule_edition_id uuid NOT NULL REFERENCES ldc_identity.identifier_rule_edition,
    captured_at timestamptz NOT NULL CHECK (isfinite(captured_at))
);
ALTER TABLE ldc_identity.enrollment_identifier_claim ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT ON ldc_identity.enrollment_identifier_claim TO ldc_identity_owner;
CREATE POLICY enrollment_claim_read ON ldc_identity.enrollment_identifier_claim
    FOR SELECT TO ldc_identity_owner USING (true);
CREATE POLICY enrollment_claim_insert ON ldc_identity.enrollment_identifier_claim
    FOR INSERT TO ldc_identity_owner WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE (effective_until) ON ldc_identity.club_configuration_edition TO ldc_identity_owner;
CREATE POLICY club_settings_read ON ldc_identity.club_configuration_edition
    FOR SELECT TO ldc_identity_owner USING (true);
CREATE POLICY club_settings_insert ON ldc_identity.club_configuration_edition
    FOR INSERT TO ldc_identity_owner WITH CHECK (true);
CREATE POLICY club_settings_supersede ON ldc_identity.club_configuration_edition
    FOR UPDATE TO ldc_identity_owner USING (effective_until IS NULL)
    WITH CHECK (effective_until > effective_from);
CREATE UNIQUE INDEX uk_current_club_configuration ON ldc_identity.club_configuration_edition ((true))
    WHERE effective_until IS NULL;
CREATE POLICY club_settings_journal ON ldc_shared.audit_event FOR SELECT TO ldc_identity_owner
    USING (action = 'identity.configuration.club_saved');

-- The content owner can receive the club name, then decide where to publish it.
CREATE ROLE ldc_club_identity_reader NOLOGIN NOBYPASSRLS;
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_club_identity_reader;

SET LOCAL ROLE ldc_identity_owner;

ALTER FUNCTION ldc_identity_api.command(jsonb, text, jsonb, uuid) RENAME TO account_command;
REVOKE EXECUTE ON FUNCTION ldc_identity_api.account_command(jsonb, text, jsonb, uuid) FROM ldc_app_runtime;

CREATE FUNCTION ldc_identity_api.command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE identifier text := p_body->>'institutional_identifier';
DECLARE previous text;
DECLARE rule_id uuid;
DECLARE account_id uuid;
DECLARE outcome jsonb;
DECLARE instant timestamptz;
BEGIN
    IF p_operation IS DISTINCT FROM 'onboard' THEN
        RETURN ldc_identity_api.account_command(p_identity, p_operation, p_body, p_correlation);
    END IF;
    IF p_correlation IS NULL OR ldc_access.valid_identity_command(issuer, subject, email,
        (p_identity->>'epoch')::bigint, p_identity->>'proof', p_operation,
        (p_identity->>'confirmed')::bigint, p_identity->>'aal', p_identity->>'assurance') IS NOT TRUE
    THEN RETURN '{"error":"forbidden"}'; END IF;

    -- Keep the binding locks and order the comparison with independent verification decisions.
    PERFORM pg_advisory_xact_lock(1301, hashtext(issuer || '/' || subject::text));
    PERFORM pg_advisory_xact_lock(1302, hashtext(issuer || '/' || email));
    SELECT a.account_identity_id, e.submitted_identifier INTO account_id, previous
    FROM ldc_identity.account_identity a LEFT JOIN ldc_identity.enrollment_identifier_claim e USING (account_identity_id)
    WHERE a.provider_namespace = issuer AND a.external_subject = subject::text;
    IF FOUND THEN
        outcome := ldc_identity_api.account_command(p_identity, p_operation, p_body, p_correlation);
        IF outcome->>'availability' = 'active' AND identifier IS NOT NULL AND previous IS NOT NULL
            AND identifier COLLATE "C" <> previous COLLATE "C" THEN RETURN '{"error":"conflict"}'; END IF;
        RETURN outcome;
    END IF;
    -- Match the historical-mailbox reservation even when validation would otherwise stop before insertion.
    IF EXISTS (SELECT FROM ldc_identity.account_identity WHERE provider_namespace = issuer
        AND lower(institutional_email COLLATE "C") = email AND person_id IS NOT NULL)
    THEN RETURN '{"error":"forbidden"}'; END IF;
    IF ldc_identity_api.governance_fixture_enabled(issuer) IS NOT TRUE THEN RETURN '{"error":"unavailable"}'; END IF;
    IF identifier IS NULL THEN RETURN '{"error":"identifier_required"}'; END IF;
    IF length(identifier) > 120 OR identifier COLLATE "C" !~ '^[A-Za-z0-9][A-Za-z0-9/-]*$'
    THEN RETURN '{"error":"invalid_input"}'; END IF;

    PERFORM pg_advisory_xact_lock(1303, 1);
    instant := clock_timestamp();
    SELECT CASE WHEN count(*) = 1 THEN (array_agg(identifier_rule_edition_id))[1] END INTO rule_id
    FROM ldc_identity.identifier_rule_edition
    WHERE rule_code = 'synthetic_exact' AND approved_specification = 'exact_text_v1'
        AND confirmed_at <= instant AND active_from <= instant AND (active_until IS NULL OR instant < active_until);
    IF rule_id IS NULL THEN RETURN '{"error":"unavailable"}'; END IF;
    IF EXISTS (SELECT FROM ldc_identity.academic_identifier_assignment
        WHERE comparison_value COLLATE "C" = identifier COLLATE "C" AND valid_from <= instant
            AND (valid_until IS NULL OR instant < valid_until))
    THEN RETURN '{"error":"identifier_conflict"}'; END IF;

    outcome := ldc_identity_api.account_command(p_identity, p_operation, p_body, p_correlation);
    IF outcome->>'availability' = 'active' THEN
        SELECT a.account_identity_id INTO STRICT account_id FROM ldc_identity.account_identity a
        WHERE a.provider_namespace = issuer AND a.external_subject = subject::text;
        -- This is a submission. The reviewed assignment and verified-standing rules remain independent.
        INSERT INTO ldc_identity.enrollment_identifier_claim VALUES (account_id, identifier, rule_id, instant);
    ELSIF outcome->>'availability' IS NOT NULL THEN
        -- Roll back the binding if the newly created account could not be projected as active.
        RAISE SQLSTATE 'PA034';
    END IF;
    RETURN outcome;
EXCEPTION WHEN SQLSTATE 'PA034' THEN
    RETURN '{"error":"unavailable"}';
END;
$$;
REVOKE ALL ON FUNCTION ldc_identity_api.command(jsonb, text, jsonb, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_identity_api.command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;

CREATE FUNCTION ldc_identity_api.club_identity_for_content_v1() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT club_name FROM ldc_identity.club_configuration_edition
    WHERE effective_from <= statement_timestamp() AND effective_until IS NULL
$$;
REVOKE ALL ON FUNCTION ldc_identity_api.club_identity_for_content_v1() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_identity_api.club_identity_for_content_v1() TO ldc_club_identity_reader;

CREATE FUNCTION ldc_identity_api.club_settings_view(p_edition uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((
        SELECT jsonb_build_object('revision', club_configuration_edition_id, 'club_name', club_name,
            'effective_from', effective_from)
        FROM ldc_identity.club_configuration_edition WHERE club_configuration_edition_id = p_edition
    ), '{"revision":null,"club_name":null,"effective_from":null}'::jsonb)
$$;

CREATE FUNCTION ldc_identity_api.club_settings(
    p_person uuid, p_body jsonb, p_correlation uuid, p_at timestamptz, p_save boolean
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE current_edition ldc_identity.club_configuration_edition%ROWTYPE;
DECLARE request_scope constant text := 'identity.club.settings.save.v1';
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE name text := btrim(p_body->>'club_name');
DECLARE edition uuid;
DECLARE actor_ref uuid;
BEGIN
    SELECT * INTO current_edition FROM ldc_identity.club_configuration_edition
    WHERE effective_until IS NULL;
    IF NOT p_save THEN
        RETURN ldc_identity_api.club_settings_view(current_edition.club_configuration_edition_id);
    END IF;
    IF request_key IS NULL OR name IS NULL OR length(name) NOT BETWEEN 1 AND 120
       OR name COLLATE "C" ~ '[[:cntrl:]]' THEN RETURN '{"error":"invalid_input"}'; END IF;
    edition := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF edition IS NOT NULL THEN RETURN ldc_identity_api.club_settings_view(edition); END IF;
    IF current_edition.club_configuration_edition_id IS DISTINCT FROM (p_body->>'expected_revision')::uuid
       OR current_edition.effective_from >= p_at THEN RETURN '{"error":"conflict"}'; END IF;

    edition := gen_random_uuid();
    actor_ref := ldc_service.write_audit(p_person, 'identity.configuration.club_saved',
        'club_configuration_edition', edition, p_correlation, NULL, 'configuration.club.manage/manage/club_identity');
    UPDATE ldc_identity.club_configuration_edition SET effective_until = p_at
    WHERE club_configuration_edition_id = current_edition.club_configuration_edition_id;
    INSERT INTO ldc_identity.club_configuration_edition
        (club_configuration_edition_id, club_name, effective_from, calendar_policy, issuer_actor_id)
    VALUES (edition, name, p_at, current_edition.calendar_policy, actor_ref);
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, edition);
    RETURN ldc_identity_api.club_settings_view(edition);
END;
$$;
REVOKE ALL ON FUNCTION ldc_identity_api.club_settings_view(uuid),
    ldc_identity_api.club_settings(uuid, jsonb, uuid, timestamptz, boolean) FROM PUBLIC;

CREATE OR REPLACE FUNCTION ldc_identity_api.workspace_directory(
    p_issuer text, p_person uuid, p_mode text, p_body jsonb, p_at timestamptz, p_limit integer
) RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(to_jsonb(item) ORDER BY item.id), '[]')
    FROM (
        SELECT DISTINCT ON (key.id) key.id, nullif(btrim(p.preferred_name), '') AS display_name,
            CASE WHEN p_mode = 'accounts' THEN a.account_identity_id END AS account_id,
            standing.value AS standing, i.permanent_ldc_number AS permanent_number, m.active_membership
        FROM ldc_identity.account_identity a
        JOIN ldc_identity.person p USING (person_id)
        LEFT JOIN ldc_identity.student_identity s USING (person_id)
        LEFT JOIN ldc_identity.membership_identity i USING (student_identity_id)
        CROSS JOIN LATERAL (SELECT CASE WHEN a.revoked_at IS NOT NULL THEN 'revoked'
            ELSE a.access_standing END AS value) standing
        CROSS JOIN LATERAL (SELECT CASE WHEN p_mode = 'accounts' THEN a.account_identity_id ELSE a.person_id END AS id) key
        CROSS JOIN LATERAL (SELECT EXISTS (SELECT FROM ldc_identity_api.effective_annual_terms(p_at) t
            WHERE t.student_identity_id = s.student_identity_id) AS active_membership) m
        WHERE a.provider_namespace = p_issuer AND a.mailbox_confirmed_at <= p_at AND a.external_subject IS NOT NULL
            AND (p_body->>'after' IS NULL OR key.id > (p_body->>'after')::uuid)
            AND (p_body->>'standing' IS NULL OR standing.value = p_body->>'standing')
            AND (p_body->>'active_membership' IS NULL OR m.active_membership = (p_body->>'active_membership')::boolean)
            AND (p_mode = 'accounts' OR standing.value = 'active')
            AND (p_mode <> 'members' OR i.membership_identity_id IS NOT NULL)
            AND (p_mode NOT IN ('role', 'nomination') OR (a.person_id <> p_person
                AND ldc_identity_api.governance_eligible_term(a.person_id, p_issuer, p_at) IS NOT NULL))
            AND (p_body->>'search' IS NULL OR
                strpos(lower(coalesce(p.preferred_name, '')), lower(p_body->>'search')) > 0 OR
                strpos(lower(coalesce(i.permanent_ldc_number, '')), lower(p_body->>'search')) > 0 OR
                (p_mode = 'accounts' AND lower(a.institutional_email) = lower(p_body->>'search')))
        ORDER BY key.id, a.account_identity_id LIMIT p_limit + 1
    ) item
$$;

CREATE OR REPLACE FUNCTION ldc_identity_api.workspace_journal(p_body jsonb, p_limit integer)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(to_jsonb(item) ORDER BY item.occurred_at DESC, item.id DESC), '[]')
    FROM (
        SELECT a.audit_event_id AS id, a.occurred_at, a.action, a.result, a.historical_actor_id AS actor_id,
            resource.data->>'type' AS resource,
            CASE WHEN resource.data->>'id' ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
                THEN (resource.data->>'id')::uuid END AS resource_id,
            g.revocation_reason AS reason
        FROM ldc_shared.audit_event a
        CROSS JOIN LATERAL (SELECT CASE WHEN a.subject_description IS JSON OBJECT
            THEN a.subject_description::jsonb END AS data) resource
        LEFT JOIN ldc_identity.role_grant g ON a.action = 'identity.governance.role_revoked'
            AND resource.data->>'type' = 'role_grant' AND g.role_grant_id::text = resource.data->>'id'
            AND g.revoked_by_actor_id = a.historical_actor_id
        WHERE (a.action = 'identity.configuration.club_saved' OR a.action ~
            '^identity[.](governance[.](role_(assigned|revoked)|succession_[a-z_]+|mandate_suspended)|verification[.](verified|rejected)|membership[.](approved|rejected|recused|year_saved|term_saved)|account[.](suspended|reactivated|revoked))$')
            AND (p_body->>'actor_id' IS NULL OR a.historical_actor_id = (p_body->>'actor_id')::uuid)
            AND (p_body->>'from_at' IS NULL OR a.occurred_at >= (p_body->>'from_at')::timestamptz)
            AND (p_body->>'until_at' IS NULL OR a.occurred_at < (p_body->>'until_at')::timestamptz)
            AND (p_body->>'action' IS NULL OR a.action = p_body->>'action')
            AND (p_body->>'resource' IS NULL OR resource.data->>'type' = p_body->>'resource')
            AND (p_body->>'before' IS NULL OR (a.occurred_at, a.audit_event_id) <
                ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY a.occurred_at DESC, a.audit_event_id DESC LIMIT p_limit + 1
    ) item
$$;

CREATE OR REPLACE FUNCTION ldc_identity_api.workspace_command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE aal text := p_identity->>'aal';
DECLARE facts jsonb;
DECLARE person uuid;
DECLARE instant timestamptz;
DECLARE mandate uuid;
DECLARE mode text := p_body->>'purpose';
DECLARE page_size integer := least(greatest(coalesce((p_body->>'limit')::integer, 20), 1), 100);
BEGIN
    IF p_correlation IS NULL OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof,
       p_operation, (p_identity->>'confirmed')::bigint, aal, p_identity->>'assurance')
       OR aal IS DISTINCT FROM 'aal2' THEN RETURN '{"error":"forbidden"}'; END IF;
    IF ldc_identity_api.governance_fixture_enabled(issuer) IS NOT TRUE THEN RETURN '{"error":"unavailable"}'; END IF;
    -- Same order as identity, governance and calendar mutations.
    PERFORM pg_advisory_xact_lock(1303, 1);
    PERFORM 1 FROM ldc_identity.account_identity
    WHERE provider_namespace = issuer AND external_subject = subject::text FOR SHARE;
    facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
    person := (facts->>'person_id')::uuid;
    IF person IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;
    instant := clock_timestamp();
    CASE p_operation
    WHEN 'workspace.directory' THEN
        IF NOT coalesce(CASE mode
            WHEN 'members' THEN ldc_identity_api.governance_permission(facts, 'membership.directory.read', 'read', 'membership_directory')
            WHEN 'accounts' THEN ldc_identity_api.account_operation_scope(facts, 'account.lifecycle.read', 'read', 'account_lifecycle')
                AND ldc_identity_api.account_lifecycle_fixture_enabled(issuer)
            WHEN 'role' THEN ldc_identity_api.governance_permission(facts, 'roles.manage', 'manage', 'governance_roles')
            WHEN 'nomination' THEN ldc_identity_api.governance_permission(facts, 'succession.manage', 'manage', 'presidential_succession')
            ELSE false END, false) OR (mode IN ('role', 'nomination') AND NOT EXISTS (
                SELECT FROM ldc_identity_api.current_presidency(issuer, instant) m WHERE m.person_id = person))
        THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM ldc_service.write_audit(person, 'identity.directory.viewed', 'person', person,
            p_correlation, NULL, 'directory/' || mode);
        RETURN ldc_identity_api.workspace_directory(issuer, person, mode, p_body, instant, page_size);
    WHEN 'workspace.succession' THEN
        IF ldc_identity_api.governance_permission(facts, 'succession.manage', 'manage', 'presidential_succession') THEN
            SELECT m.mandate_id INTO mandate FROM ldc_identity_api.current_presidency(issuer, instant) m WHERE m.person_id = person;
        END IF;
        RETURN ldc_identity_api.workspace_succession(person, mandate, p_body, instant, page_size);
    WHEN 'workspace.audit', 'workspace.audit.export' THEN
        IF NOT ldc_identity_api.governance_permission(facts, 'audit.read', 'read', 'governance_history')
        THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM ldc_service.write_audit(person, CASE p_operation WHEN 'workspace.audit.export'
            THEN 'identity.governance.journal_exported' ELSE 'identity.governance.journal_viewed' END,
            'person', person, p_correlation, NULL, 'audit.read/read/governance_history');
        RETURN ldc_identity_api.workspace_journal(p_body, CASE p_operation WHEN 'workspace.audit.export' THEN 500 ELSE page_size END);
    WHEN 'workspace.club', 'workspace.club.save' THEN
        IF NOT ldc_identity_api.governance_permission(facts, 'configuration.club.manage', 'manage', 'club_identity')
        THEN RETURN '{"error":"forbidden"}'; END IF;
        RETURN ldc_identity_api.club_settings(person, p_body, p_correlation, instant, p_operation = 'workspace.club.save');
    WHEN 'workspace.policies', 'workspace.terms', 'workspace.term.save' THEN
        IF NOT ldc_identity_api.governance_permission(facts, 'configuration.manage', 'manage', 'membership_calendar')
        THEN RETURN '{"error":"forbidden"}'; END IF;
        IF p_operation = 'workspace.term.save' THEN
            RETURN ldc_identity_api.workspace_save_term(person, p_body, p_correlation, instant);
        ELSIF p_operation = 'workspace.terms' THEN
            RETURN (SELECT coalesce(jsonb_agg(jsonb_build_object('id', i.calendar_interval_id,
                'label', i.label, 'starts_on', i.start_date, 'ends_on', i.end_date)
                ORDER BY i.calendar_interval_id), '[]') FROM (
                    SELECT calendar_interval_id, label, start_date, end_date FROM ldc_identity.calendar_interval
                    WHERE academic_year_id = (p_body->>'year_id')::uuid AND interval_kind = 'term'
                        AND (p_body->>'after' IS NULL OR calendar_interval_id > (p_body->>'after')::uuid)
                    ORDER BY calendar_interval_id LIMIT page_size + 1
                ) i);
        END IF;
        RETURN (SELECT coalesce(jsonb_agg(jsonb_build_object('id', p.review_policy_edition_id,
            'version', p.terms_version, 'edition', p.edition, 'evidence_rules', p.evidence_rules,
            'confirmed_at', p.confirmed_at, 'requires_additional_evidence',
            p.requires_additional_evidence) ORDER BY p.review_policy_edition_id), '[]') FROM (
                SELECT e.* FROM ldc_identity.review_policy_edition e
                WHERE e.purpose = 'membership' AND e.confirmed_at <= instant
                    AND nullif(btrim(e.terms_version), '') IS NOT NULL AND nullif(btrim(e.terms_text), '') IS NOT NULL
                    AND (p_body->>'after' IS NULL OR e.review_policy_edition_id > (p_body->>'after')::uuid)
                ORDER BY e.review_policy_edition_id LIMIT page_size + 1
            ) p);
    ELSE RETURN '{"error":"invalid_input"}';
    END CASE;
EXCEPTION WHEN invalid_text_representation OR invalid_datetime_format OR datetime_field_overflow THEN
    RETURN '{"error":"invalid_input"}';
END;
$$;

RESET ROLE;
