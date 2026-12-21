-- Package A scoped discovery, audit and academic term administration.
SET LOCAL search_path = pg_catalog;

GRANT SELECT (occurred_at, result) ON ldc_shared.audit_event TO ldc_identity_owner;
CREATE POLICY identity_journal_projection ON ldc_shared.audit_event FOR SELECT TO ldc_identity_owner
    USING (action ~ '^identity[.](governance[.](role_(assigned|revoked)|succession_[a-z_]+|mandate_suspended)|verification[.](verified|rejected)|membership[.](approved|rejected|recused|year_saved|term_saved)|account[.](suspended|reactivated|revoked))$');

GRANT SELECT (calendar_interval_id, interval_kind, label), INSERT,
    UPDATE (label, start_date, end_date) ON ldc_identity.calendar_interval TO ldc_identity_owner;
CREATE POLICY identity_named_terms_insert ON ldc_identity.calendar_interval FOR INSERT TO ldc_identity_owner
    WITH CHECK (interval_kind = 'term');
CREATE POLICY identity_named_terms_update ON ldc_identity.calendar_interval FOR UPDATE TO ldc_identity_owner
    USING (interval_kind = 'term') WITH CHECK (interval_kind = 'term');

SET LOCAL ROLE ldc_identity_owner;

CREATE FUNCTION ldc_identity_api.workspace_directory(
    p_issuer text, p_person uuid, p_mode text, p_body jsonb, p_at timestamptz, p_limit integer
) RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(to_jsonb(item) ORDER BY item.id), '[]')
    FROM (
        SELECT DISTINCT ON (key.id) key.id, nullif(btrim(p.preferred_name), '') AS display_name,
            CASE WHEN p_mode = 'accounts' THEN a.account_identity_id END AS account_id,
            a.access_standing AS standing, i.permanent_ldc_number AS permanent_number, m.active_membership
        FROM ldc_identity.account_identity a
        JOIN ldc_identity.person p USING (person_id)
        LEFT JOIN ldc_identity.student_identity s USING (person_id)
        LEFT JOIN ldc_identity.membership_identity i USING (student_identity_id)
        CROSS JOIN LATERAL (SELECT CASE WHEN p_mode = 'accounts' THEN a.account_identity_id ELSE a.person_id END AS id) key
        CROSS JOIN LATERAL (SELECT EXISTS (SELECT FROM ldc_identity_api.effective_annual_terms(p_at) t
            WHERE t.student_identity_id = s.student_identity_id) AS active_membership) m
        WHERE a.provider_namespace = p_issuer AND a.mailbox_confirmed_at <= p_at AND a.external_subject IS NOT NULL
            AND (p_body->>'after' IS NULL OR key.id > (p_body->>'after')::uuid)
            AND (p_body->>'standing' IS NULL OR a.access_standing = p_body->>'standing')
            AND (p_body->>'active_membership' IS NULL OR m.active_membership = (p_body->>'active_membership')::boolean)
            AND (p_mode = 'accounts' OR (a.access_standing = 'active' AND a.revoked_at IS NULL))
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

CREATE FUNCTION ldc_identity_api.workspace_succession(
    p_person uuid, p_mandate uuid, p_body jsonb, p_at timestamptz, p_limit integer
) RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg((ldc_identity_api.succession_view(item.id, p_at) - 'closure_evidence') ||
        jsonb_build_object('outgoing_person_id', item.outgoing_person_id,
            'outgoing_name', item.outgoing_name, 'nominee_name', item.nominee_name,
            'current_operator', coalesce(item.mandate_id = p_mandate, false))
        ORDER BY item.proposed_at DESC, item.id DESC), '[]')
    FROM (
        SELECT q.succession_request_id AS id, q.proposed_at, m.presidential_mandate_id AS mandate_id,
            g.person_id AS outgoing_person_id, outgoing.preferred_name AS outgoing_name,
            nominee.preferred_name AS nominee_name
        FROM ldc_identity.succession_request q
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = q.nominee_membership_id
        JOIN ldc_identity.student_identity s USING (student_identity_id)
        JOIN ldc_identity.person nominee ON nominee.person_id = s.person_id
        JOIN ldc_identity.presidential_mandate m ON m.presidential_mandate_id = q.outgoing_mandate_id
        JOIN ldc_identity.role_grant g ON g.role_grant_id = m.role_grant_id
        JOIN ldc_identity.person outgoing ON outgoing.person_id = g.person_id
        WHERE (s.person_id = p_person OR g.person_id = p_person OR m.presidential_mandate_id = p_mandate)
            AND (p_body->>'before' IS NULL OR (q.proposed_at, q.succession_request_id) <
                ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY q.proposed_at DESC, q.succession_request_id DESC LIMIT p_limit + 1
    ) item
$$;

CREATE FUNCTION ldc_identity_api.workspace_journal(p_body jsonb, p_limit integer)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(to_jsonb(item) ORDER BY item.occurred_at DESC, item.id DESC), '[]')
    FROM (
        SELECT a.audit_event_id AS id, a.occurred_at, a.action, a.result, a.historical_actor_id AS actor_id,
            resource.data->>'type' AS resource,
            CASE WHEN resource.data->>'id' ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
                THEN resource.data->>'id' END AS resource_id
        FROM ldc_shared.audit_event a
        CROSS JOIN LATERAL (SELECT CASE WHEN a.subject_description IS JSON OBJECT
            THEN a.subject_description::jsonb END AS data) resource
        WHERE a.action ~ '^identity[.](governance[.](role_(assigned|revoked)|succession_[a-z_]+|mandate_suspended)|verification[.](verified|rejected)|membership[.](approved|rejected|recused|year_saved|term_saved)|account[.](suspended|reactivated|revoked))$'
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

CREATE FUNCTION ldc_identity_api.workspace_save_term(
    p_person uuid, p_body jsonb, p_correlation uuid, p_at timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE year_id uuid := (p_body->>'year_id')::uuid;
DECLARE term_id uuid := (p_body->>'term_id')::uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope constant text := 'identity.membership.term.save.v1';
DECLARE calendar ldc_identity.academic_year%ROWTYPE;
DECLARE first_day date := (p_body->>'starts_on')::date;
DECLARE last_day date := (p_body->>'ends_on')::date;
DECLARE term_label text := btrim(p_body->>'label');
DECLARE today date := (p_at AT TIME ZONE 'Africa/Algiers')::date;
DECLARE receipt uuid;
BEGIN
    IF request_key IS NULL OR term_label IS NULL OR length(term_label) NOT BETWEEN 1 AND 120
       OR first_day IS NULL OR last_day IS NULL OR first_day >= last_day
    THEN RETURN '{"error":"invalid_calendar"}'; END IF;
    receipt := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF receipt IS NOT NULL THEN
        RETURN ldc_identity_api.membership_year(year_id, p_at);
    END IF;
    SELECT * INTO calendar FROM ldc_identity.academic_year WHERE academic_year_id = year_id FOR UPDATE;
    IF NOT FOUND THEN RETURN '{"error":"membership_not_found"}'; END IF;
    IF calendar.membership_revision IS DISTINCT FROM (p_body->>'expected_revision')::bigint
    THEN RETURN '{"error":"conflict"}'; END IF;
    IF first_day < calendar.starts_on OR last_day > calendar.ends_on THEN RETURN '{"error":"invalid_calendar"}'; END IF;
    IF first_day <= today THEN RETURN '{"error":"calendar_in_use"}'; END IF;
    IF EXISTS (SELECT FROM ldc_identity.calendar_interval i WHERE i.academic_year_id = year_id
        AND i.interval_kind = 'term' AND i.calendar_interval_id IS DISTINCT FROM term_id
        AND daterange(i.start_date, i.end_date, '[)') && daterange(first_day, last_day, '[)'))
    THEN RETURN '{"error":"invalid_calendar"}'; END IF;
    IF term_id IS NULL THEN
        term_id := gen_random_uuid();
        INSERT INTO ldc_identity.calendar_interval(calendar_interval_id, interval_kind, label, start_date, end_date, academic_year_id)
        VALUES (term_id, 'term', term_label, first_day, last_day, year_id);
    ELSE
        UPDATE ldc_identity.calendar_interval SET label = term_label, start_date = first_day, end_date = last_day
        WHERE academic_year_id = year_id AND calendar_interval_id = term_id AND interval_kind = 'term' AND start_date > today;
        IF NOT FOUND THEN RETURN '{"error":"calendar_in_use"}'; END IF;
    END IF;
    UPDATE ldc_identity.academic_year SET membership_revision = calendar.membership_revision + 1 WHERE academic_year_id = year_id;
    PERFORM ldc_service.write_audit(p_person, 'identity.membership.term_saved', 'calendar_interval', term_id,
        p_correlation, NULL, 'configuration.manage/membership_calendar');
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, term_id);
    RETURN ldc_identity_api.membership_year(year_id, p_at);
END;
$$;

CREATE FUNCTION ldc_identity_api.workspace_command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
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
            'version', p.terms_version, 'confirmed_at', p.confirmed_at, 'requires_additional_evidence',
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

REVOKE ALL ON FUNCTION ldc_identity_api.workspace_directory(text, uuid, text, jsonb, timestamptz, integer),
    ldc_identity_api.workspace_succession(uuid, uuid, jsonb, timestamptz, integer),
    ldc_identity_api.workspace_journal(jsonb, integer),
    ldc_identity_api.workspace_save_term(uuid, jsonb, uuid, timestamptz),
    ldc_identity_api.workspace_command(jsonb, text, jsonb, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_identity_api.workspace_command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;
RESET ROLE;
