-- Work Package C (050): Communications owner, API schema, RLS boundaries,
-- announcement lifecycle, schedule approvals, D031 audience resolution,
-- authorized feed, attachment reauthorization, and personal read state.
SET LOCAL search_path = pg_catalog;

-- 1. Dedicated login-less owner and private API schema (mirrors A/E pattern).
CREATE ROLE ldc_comms_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_comms_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_comms_api AUTHORIZATION ldc_comms_owner;
SET LOCAL ROLE ldc_comms_owner;
REVOKE ALL ON SCHEMA ldc_comms_api FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA ldc_comms_api TO ldc_app_runtime, ldc_worker_runtime;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
RESET ROLE;

GRANT USAGE ON SCHEMA ldc_comms, ldc_ops, ldc_shared, ldc_identity, ldc_event, ldc_content TO ldc_comms_owner;
GRANT USAGE ON DOMAIN ldc_shared.language_code TO ldc_comms_owner;

-- 2. Reuse existing WP-A identity/audience verification functions without modifying A.
SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_comms_owner;
GRANT EXECUTE ON FUNCTION
    ldc_access.current_actor(text, uuid, text, bigint, text),
    ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text),
    ldc_access.institutional_account_available_v1(text, uuid, timestamptz),
    ldc_access.announcement_identity_matches_v1(boolean, boolean, text[], uuid),
    ldc_access.announcement_recipient_available_v1(uuid)
TO ldc_comms_owner;
RESET ROLE;

-- 3. Reuse shared audit and idempotency services.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_comms_owner;
GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text, text),
    ldc_service.completed_identity_request(text, uuid, uuid, jsonb),
    ldc_service.complete_identity_request(text, uuid, uuid, jsonb, uuid)
TO ldc_comms_owner;
RESET ROLE;

-- 4. Least-privilege table grants (no DELETE anywhere; immutable history preserved).
GRANT SELECT, INSERT, UPDATE ON
    ldc_comms.announcement,
    ldc_comms.announcement_edition,
    ldc_comms.announcement_translation,
    ldc_comms.audience_criterion,
    ldc_comms.announcement_read,
    ldc_comms.announcement_schedule_approval
TO ldc_comms_owner;

GRANT SELECT, INSERT ON
    ldc_comms.recipient_snapshot,
    ldc_comms.audience_role,
    ldc_comms.audience_event,
    ldc_comms.announcement_attachment,
    ldc_comms.recipient_match,
    ldc_comms.recipient_role_match,
    ldc_comms.recipient_event_match
TO ldc_comms_owner;

-- Narrow read-only cross-package projections required by FKs and D031 rules.
-- role_grant read is strictly limited to resolving real role_grant_id UUIDs for RC12.
GRANT SELECT (role_grant_id, person_id, role_id, starts_at, ends_at, granted_at, revoked_at)
    ON ldc_identity.role_grant TO ldc_comms_owner;
GRANT SELECT (role_designation) ON ldc_identity.role TO ldc_comms_owner;
GRANT SELECT (person_id, preferred_language_code) ON ldc_identity.person TO ldc_comms_owner;
GRANT SELECT (student_identity_id, person_id) ON ldc_identity.student_identity TO ldc_comms_owner;
GRANT SELECT (event_id, publication_standing, cancelled_at) ON ldc_event.event TO ldc_comms_owner;
GRANT SELECT (event_registration_id, event_id, student_identity_id, registration_standing, confirmed_at, cancelled_at)
    ON ldc_event.event_registration TO ldc_comms_owner;
GRANT SELECT (media_asset_id, purpose, media_kind, classification, clearance, approval_standing,
              withdrawn_at, soft_deleted_at, purged_at)
    ON ldc_content.media_asset TO ldc_comms_owner;
GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_comms_owner;

-- Scoped operations access for C-owned outbox intents and synthetic worker jobs.
GRANT SELECT, INSERT, UPDATE ON
    ldc_ops.transactional_outbox,
    ldc_ops.background_job,
    ldc_ops.job_attempt,
    ldc_ops.worker_lease
TO ldc_comms_owner;
GRANT SELECT, INSERT, UPDATE ON ldc_ops.idempotency_record TO ldc_comms_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_comms.announcement',
        'ldc_comms.announcement_edition',
        'ldc_comms.announcement_translation',
        'ldc_comms.audience_criterion',
        'ldc_comms.announcement_read',
        'ldc_comms.announcement_schedule_approval'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_insert ON %s FOR INSERT TO ldc_comms_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_update ON %s FOR UPDATE TO ldc_comms_owner USING (true) WITH CHECK (true)', tab);
    END LOOP;

    FOREACH tab IN ARRAY ARRAY[
        'ldc_comms.recipient_snapshot',
        'ldc_comms.audience_role',
        'ldc_comms.audience_event',
        'ldc_comms.announcement_attachment',
        'ldc_comms.recipient_match',
        'ldc_comms.recipient_role_match',
        'ldc_comms.recipient_event_match'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_insert ON %s FOR INSERT TO ldc_comms_owner WITH CHECK (true)', tab);
    END LOOP;

    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.role_grant',
        'ldc_identity.role',
        'ldc_identity.person',
        'ldc_identity.student_identity',
        'ldc_event.event',
        'ldc_event.event_registration',
        'ldc_content.media_asset',
        'ldc_shared.historical_actor'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

-- Strict producer/work-kind RLS on shared operations tables so C never reads or mutates A/B/E/shared jobs.
CREATE POLICY comms_outbox_select ON ldc_ops.transactional_outbox FOR SELECT TO ldc_comms_owner
    USING (producer_module = 'communications');
CREATE POLICY comms_outbox_insert ON ldc_ops.transactional_outbox FOR INSERT TO ldc_comms_owner
    WITH CHECK (producer_module = 'communications');
CREATE POLICY comms_outbox_update ON ldc_ops.transactional_outbox FOR UPDATE TO ldc_comms_owner
    USING (producer_module = 'communications') WITH CHECK (producer_module = 'communications');

CREATE POLICY comms_job_select ON ldc_ops.background_job FOR SELECT TO ldc_comms_owner
    USING (work_kind IN (
        'announcement.publish.synthetic.v1',
        'notification.comms.synthetic.v1',
        'reminder.synthetic.v1',
        'comms.reply.synthetic.v1'
    ));
CREATE POLICY comms_job_insert ON ldc_ops.background_job FOR INSERT TO ldc_comms_owner
    WITH CHECK (work_kind IN (
        'announcement.publish.synthetic.v1',
        'notification.comms.synthetic.v1',
        'reminder.synthetic.v1',
        'comms.reply.synthetic.v1'
    ));
CREATE POLICY comms_job_update ON ldc_ops.background_job FOR UPDATE TO ldc_comms_owner
    USING (work_kind IN (
        'announcement.publish.synthetic.v1',
        'notification.comms.synthetic.v1',
        'reminder.synthetic.v1',
        'comms.reply.synthetic.v1'
    ))
    WITH CHECK (work_kind IN (
        'announcement.publish.synthetic.v1',
        'notification.comms.synthetic.v1',
        'reminder.synthetic.v1',
        'comms.reply.synthetic.v1'
    ));

CREATE POLICY comms_attempt_select ON ldc_ops.job_attempt FOR SELECT TO ldc_comms_owner
    USING (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = job_attempt.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));
CREATE POLICY comms_attempt_insert ON ldc_ops.job_attempt FOR INSERT TO ldc_comms_owner
    WITH CHECK (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = job_attempt.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));
CREATE POLICY comms_attempt_update ON ldc_ops.job_attempt FOR UPDATE TO ldc_comms_owner
    USING (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = job_attempt.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = job_attempt.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));

CREATE POLICY comms_lease_select ON ldc_ops.worker_lease FOR SELECT TO ldc_comms_owner
    USING (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = worker_lease.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));
CREATE POLICY comms_lease_insert ON ldc_ops.worker_lease FOR INSERT TO ldc_comms_owner
    WITH CHECK (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = worker_lease.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));
CREATE POLICY comms_lease_update ON ldc_ops.worker_lease FOR UPDATE TO ldc_comms_owner
    USING (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = worker_lease.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM ldc_ops.background_job j
        WHERE j.job_id = worker_lease.job_id
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
    ));

CREATE POLICY comms_idempotency_select ON ldc_ops.idempotency_record FOR SELECT TO ldc_comms_owner
    USING (operation_scope LIKE 'comms.%');
CREATE POLICY comms_idempotency_insert ON ldc_ops.idempotency_record FOR INSERT TO ldc_comms_owner
    WITH CHECK (operation_scope LIKE 'comms.%');
CREATE POLICY comms_idempotency_update ON ldc_ops.idempotency_record FOR UPDATE TO ldc_comms_owner
    USING (operation_scope LIKE 'comms.%') WITH CHECK (operation_scope LIKE 'comms.%');

-- Additional integrity checks for announcement lifecycle values.
ALTER TABLE ldc_comms.announcement_edition
    ADD CONSTRAINT ck_c02_stage CHECK (release_stage IN ('draft', 'scheduled', 'published', 'archived'));
ALTER TABLE ldc_comms.audience_criterion
    ADD CONSTRAINT ck_c04_kind CHECK (audience_kind IN ('public', 'verified_student', 'active_member', 'role', 'event_participants'));

CREATE INDEX idx_comms_edition_announcement ON ldc_comms.announcement_edition (announcement_id, release_stage);
CREATE INDEX idx_comms_edition_published ON ldc_comms.announcement_edition (published_at DESC, announcement_edition_id DESC)
    WHERE release_stage = 'published' AND archived_at IS NULL;
CREATE INDEX idx_comms_recipient_match_criterion ON ldc_comms.recipient_match (audience_criterion_id, recipient_snapshot_id);

-- 5. Owner functions in ldc_comms_api.
SET LOCAL ROLE ldc_comms_owner;

-- Disposable local synthetic activation guard (never enabled on hosted/production databases).
CREATE TABLE ldc_comms_api.comms_fixture_activation (
    server_started_at timestamptz NOT NULL PRIMARY KEY
);
REVOKE ALL ON ldc_comms_api.comms_fixture_activation FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION ldc_comms_api.fixture_enabled(p_issuer text) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT current_database() = 'ldc_008_009_validation'
       AND current_setting('cluster_name') ~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       AND inet_server_addr() IS NULL
       AND current_setting('listen_addresses') = ''
       AND p_issuer = 'https://auth.fixture.invalid/auth/v1'
       AND EXISTS (
           SELECT 1 FROM ldc_comms_api.comms_fixture_activation a
           WHERE a.server_started_at = pg_postmaster_start_time()
       )
$$;

CREATE FUNCTION ldc_comms_api.require_synthetic(p_issuer text) RETURNS void
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
BEGIN
    IF ldc_comms_api.fixture_enabled(p_issuer) IS NOT TRUE THEN
        RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'comms_unavailable';
    END IF;
END;
$$;

CREATE FUNCTION ldc_comms_api.raise_err(p_code text, p_sqlstate text DEFAULT 'P0001') RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path = pg_catalog AS $$
BEGIN
    RAISE EXCEPTION USING ERRCODE = p_sqlstate, MESSAGE = p_code;
END;
$$;

CREATE FUNCTION ldc_comms_api.has_permission(
    p_actor jsonb, p_aal text, p_perm text, p_op text, p_scope text
) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT p_actor IS NOT NULL
       AND coalesce((p_actor->>'student_verified')::boolean, false)
       AND (
           NOT EXISTS (
               SELECT 1 FROM jsonb_array_elements(coalesce(p_actor->'grants', '[]'::jsonb)) g
               WHERE coalesce((g->>'privileged')::boolean, false)
           )
           OR p_aal = 'aal2'
       )
       AND EXISTS (
           SELECT 1 FROM jsonb_array_elements(coalesce(p_actor->'grants', '[]'::jsonb)) g
           WHERE g->>'permission' = p_perm
             AND g->>'operation' = p_op
             AND g->>'scope' = p_scope
       )
$$;

CREATE FUNCTION ldc_comms_api.require_actor_command(p_identity jsonb, p_operation text) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_issuer text := p_identity->>'issuer';
    v_actor jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic(v_issuer);
    IF NOT coalesce(ldc_access.valid_identity_command(
        v_issuer,
        (p_identity->>'subject')::uuid,
        p_identity->>'email',
        (p_identity->>'epoch')::bigint,
        p_identity->>'proof',
        p_operation,
        (p_identity->>'confirmed')::bigint,
        p_identity->>'aal',
        p_identity->>'assurance'
    ), false) THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;
    v_actor := ldc_access.current_actor(
        v_issuer, (p_identity->>'subject')::uuid, p_identity->>'email',
        (p_identity->>'epoch')::bigint, p_identity->>'proof'
    );
    IF v_actor IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;
    RETURN v_actor;
END;
$$;

CREATE FUNCTION ldc_comms_api.require_actor_read(p_identity jsonb) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_issuer text := p_identity->>'issuer';
    v_actor jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic(v_issuer);
    v_actor := ldc_access.current_actor(
        v_issuer, (p_identity->>'subject')::uuid, p_identity->>'email',
        (p_identity->>'epoch')::bigint, p_identity->>'proof'
    );
    IF v_actor IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;
    RETURN v_actor;
END;
$$;

CREATE FUNCTION ldc_comms_api.resolve_historical_actor(
    p_person uuid, p_action text, p_type text, p_target uuid, p_correlation uuid, p_reason text, p_authority text
) RETURNS uuid LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_hist uuid;
BEGIN
    PERFORM ldc_service.write_audit(p_person, p_action, p_type, p_target, p_correlation, p_reason, p_authority);
    SELECT historical_actor_id INTO STRICT v_hist FROM ldc_shared.historical_actor WHERE person_id = p_person;
    RETURN v_hist;
END;
$$;

-- Narrow D07 clearance check contract (stays fail-closed on missing/unapproved/withdrawn/restricted assets).
CREATE FUNCTION ldc_comms_api.is_asset_cleared(p_asset uuid, p_public boolean) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_content.media_asset m
        WHERE m.media_asset_id = p_asset
          AND m.purpose = 'announcement'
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

-- Check whether an edition has a public audience criterion.
CREATE FUNCTION ldc_comms_api.edition_is_public(p_edition uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_comms.audience_criterion c
        WHERE c.announcement_edition_id = p_edition AND c.audience_kind = 'public'
    )
$$;

-- Check whether a restricted edition has ALL attachments cleared for its visibility.
CREATE FUNCTION ldc_comms_api.edition_attachments_cleared(p_edition uuid, p_public boolean) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT NOT EXISTS (
        SELECT 1 FROM ldc_comms.announcement_attachment a
        WHERE a.announcement_edition_id = p_edition
          AND NOT ldc_comms_api.is_asset_cleared(a.media_asset_id, p_public)
    )
$$;

-- D031: Resolve current matching status for ONE person against an edition's ORIGINAL snapshot grounds.
-- Requires: (1) original inclusion in recipient_snapshot, AND (2) current qualification on >= 1 original criterion.
-- Requalification is allowed; late joiners with no snapshot row are always denied.
CREATE FUNCTION ldc_comms_api.person_matches_original_edition(
    p_edition uuid, p_person uuid, p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE
    v_snapshot uuid;
    v_verified_needed boolean;
    v_member_needed boolean;
    v_roles text[];
    v_has_identity_match boolean := false;
    v_has_event_match boolean := false;
BEGIN
    IF p_person IS NULL THEN RETURN false; END IF;

    SELECT s.recipient_snapshot_id INTO v_snapshot
    FROM ldc_comms.recipient_snapshot s
    WHERE s.announcement_edition_id = p_edition AND s.person_id = p_person;
    IF v_snapshot IS NULL THEN RETURN false; END IF;

    IF ldc_access.announcement_recipient_available_v1(p_person) IS NOT TRUE THEN
        RETURN false;
    END IF;

    SELECT
        bool_or(c.audience_kind = 'verified_student'),
        bool_or(c.audience_kind = 'active_member'),
        coalesce(array_agg(DISTINCT ar.role_id) FILTER (WHERE c.audience_kind = 'role' AND ar.role_id IS NOT NULL), ARRAY[]::text[])
    INTO v_verified_needed, v_member_needed, v_roles
    FROM ldc_comms.recipient_match rm
    JOIN ldc_comms.audience_criterion c ON c.audience_criterion_id = rm.audience_criterion_id
    LEFT JOIN ldc_comms.audience_role ar ON ar.audience_criterion_id = c.audience_criterion_id
    WHERE rm.recipient_snapshot_id = v_snapshot
      AND c.announcement_edition_id = p_edition
      AND c.audience_kind IN ('verified_student', 'active_member', 'role');

    IF coalesce(v_verified_needed, false) OR coalesce(v_member_needed, false) OR cardinality(v_roles) > 0 THEN
        SELECT EXISTS (
            SELECT 1 FROM ldc_access.announcement_identity_matches_v1(
                coalesce(v_verified_needed, false),
                coalesce(v_member_needed, false),
                v_roles,
                p_person
            ) m
            WHERE m.person_id = p_person
              AND (m.verified_match OR m.active_member_match OR cardinality(m.role_matches) > 0)
        ) INTO v_has_identity_match;
    END IF;

    IF v_has_identity_match THEN RETURN true; END IF;

    -- Confirmed event participants only (original event criteria preserved in recipient_match).
    SELECT EXISTS (
        SELECT 1
        FROM ldc_comms.recipient_match rm
        JOIN ldc_comms.audience_criterion c ON c.audience_criterion_id = rm.audience_criterion_id
        JOIN ldc_comms.audience_event ae ON ae.audience_criterion_id = c.audience_criterion_id
        JOIN ldc_event.event_registration er ON er.event_id = ae.event_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE rm.recipient_snapshot_id = v_snapshot
          AND c.announcement_edition_id = p_edition
          AND c.audience_kind = 'event_participants'
          AND si.person_id = p_person
          AND er.registration_standing = 'confirmed'
          AND er.confirmed_at IS NOT NULL
          AND er.cancelled_at IS NULL
    ) INTO v_has_event_match;

    RETURN v_has_event_match;
END;
$$;

-- Pick best translation with D032 fallback: requested -> en -> fr -> ar.
CREATE FUNCTION ldc_comms_api.pick_translation(p_edition uuid, p_locale text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'language', t.language_code,
        'direction', CASE WHEN t.language_code = 'ar' THEN 'rtl' ELSE 'ltr' END,
        'subject', t.subject,
        'message', t.message
    )
    FROM ldc_comms.announcement_translation t
    WHERE t.announcement_edition_id = p_edition
    ORDER BY CASE t.language_code
        WHEN coalesce(p_locale, 'en') THEN 0
        WHEN 'en' THEN 1
        WHEN 'fr' THEN 2
        ELSE 3
    END
    LIMIT 1
$$;

-- Atomic TX-08 publisher: freezes D031 union snapshot, preserves all qualifying grounds,
-- checks attachment clearance, records audit + announcement.published outbox intent.
CREATE FUNCTION ldc_comms_api.publish_edition_internal(
    p_edition uuid, p_publisher_person uuid, p_correlation uuid, p_reason text
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_edition ldc_comms.announcement_edition%ROWTYPE;
    v_now timestamptz := clock_timestamp();
    v_is_public boolean;
    v_criteria_count integer;
    v_translation_count integer;
    v_hist uuid;
    v_recipient_count integer := 0;
    v_intent uuid;
    v_prior_pub uuid;
BEGIN
    -- Lock parent announcement row first for consistent ordering (TX-08).
    PERFORM 1 FROM ldc_comms.announcement a
    WHERE a.announcement_id = (SELECT e.announcement_id FROM ldc_comms.announcement_edition e WHERE e.announcement_edition_id = p_edition)
    FOR UPDATE;
    SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = p_edition FOR UPDATE;
    IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
    IF v_edition.release_stage NOT IN ('draft', 'scheduled') THEN
        PERFORM ldc_comms_api.raise_err('edition_immutable');
    END IF;
    IF v_edition.release_stage = 'scheduled' AND (p_reason <> 'scheduled_publish' OR v_edition.scheduled_for > v_now) THEN
        PERFORM ldc_comms_api.raise_err('edition_immutable');
    END IF;

    SELECT count(*) INTO v_translation_count FROM ldc_comms.announcement_translation WHERE announcement_edition_id = p_edition;
    IF v_translation_count = 0 THEN PERFORM ldc_comms_api.raise_err('translation_required'); END IF;

    SELECT count(*) INTO v_criteria_count FROM ldc_comms.audience_criterion WHERE announcement_edition_id = p_edition;
    IF v_criteria_count = 0 THEN PERFORM ldc_comms_api.raise_err('audience_required'); END IF;

    v_is_public := ldc_comms_api.edition_is_public(p_edition);

    -- Validate roles and events referenced by criteria exist.
    IF EXISTS (
        SELECT 1 FROM ldc_comms.audience_criterion c
        JOIN ldc_comms.audience_role ar ON ar.audience_criterion_id = c.audience_criterion_id
        WHERE c.announcement_edition_id = p_edition AND NOT EXISTS (
            SELECT 1 FROM ldc_identity.role r WHERE r.role_designation = ar.role_id
        )
    ) THEN PERFORM ldc_comms_api.raise_err('invalid_audience_role'); END IF;

    IF EXISTS (
        SELECT 1 FROM ldc_comms.audience_criterion c
        LEFT JOIN ldc_comms.audience_role ar ON ar.audience_criterion_id = c.audience_criterion_id
        WHERE c.announcement_edition_id = p_edition AND c.audience_kind = 'role' AND ar.role_id IS NULL
    ) THEN PERFORM ldc_comms_api.raise_err('invalid_audience_role'); END IF;

    IF EXISTS (
        SELECT 1 FROM ldc_comms.audience_criterion c
        LEFT JOIN ldc_comms.audience_event ae ON ae.audience_criterion_id = c.audience_criterion_id
        LEFT JOIN ldc_event.event e ON e.event_id = ae.event_id
        WHERE c.announcement_edition_id = p_edition AND c.audience_kind = 'event_participants' AND e.event_id IS NULL
    ) THEN PERFORM ldc_comms_api.raise_err('invalid_audience_event'); END IF;

    -- D031: Public editions (including mixed public + targeted) require public clearance on EVERY attachment.
    IF NOT ldc_comms_api.edition_attachments_cleared(p_edition, v_is_public) THEN
        PERFORM ldc_comms_api.raise_err('attachment_not_cleared');
    END IF;

    -- Resolve all grounds in one statement snapshot. Each evidence row refers to
    -- the same release-time view of identity and confirmed participation.
    WITH identity_criteria AS MATERIALIZED (
        SELECT audience_criterion_id, audience_kind, criterion_order
        FROM ldc_comms.audience_criterion
        WHERE announcement_edition_id = p_edition AND audience_kind IN ('verified_student', 'active_member')
    ), grounds AS MATERIALIZED (
        SELECT c.audience_criterion_id, c.audience_kind::text AS kind, c.criterion_order,
               m.person_id, NULL::uuid AS role_grant_id, NULL::uuid AS event_registration_id
        FROM identity_criteria c
        CROSS JOIN LATERAL ldc_access.announcement_identity_matches_v1(
            c.audience_kind = 'verified_student', c.audience_kind = 'active_member', ARRAY[]::text[], NULL
        ) m
        WHERE ((c.audience_kind = 'verified_student' AND m.verified_match)
            OR (c.audience_kind = 'active_member' AND m.active_member_match))
        UNION ALL
        SELECT c.audience_criterion_id, c.audience_kind::text, c.criterion_order,
               m.person_id, rg.role_grant_id, NULL::uuid
        FROM ldc_comms.audience_criterion c
        JOIN ldc_comms.audience_role ar USING (audience_criterion_id)
        CROSS JOIN LATERAL ldc_access.announcement_identity_matches_v1(false, false, ARRAY[ar.role_id], NULL) m
        JOIN ldc_identity.role_grant rg ON rg.person_id = m.person_id AND rg.role_id = ANY(m.role_matches)
        WHERE c.announcement_edition_id = p_edition AND c.audience_kind = 'role'
          AND rg.granted_at <= v_now AND rg.starts_at <= v_now AND rg.revoked_at IS NULL
          AND (rg.ends_at IS NULL OR v_now < rg.ends_at)
        UNION ALL
        SELECT c.audience_criterion_id, c.audience_kind::text, c.criterion_order,
               si.person_id, NULL::uuid, er.event_registration_id
        FROM ldc_comms.audience_criterion c
        JOIN ldc_comms.audience_event ae USING (audience_criterion_id)
        JOIN ldc_event.event_registration er ON er.event_id = ae.event_id
        JOIN ldc_identity.student_identity si USING (student_identity_id)
        WHERE c.announcement_edition_id = p_edition AND c.audience_kind = 'event_participants'
          AND er.registration_standing = 'confirmed' AND er.confirmed_at IS NOT NULL AND er.cancelled_at IS NULL
          AND ldc_access.announcement_recipient_available_v1(si.person_id)
    ), recipients AS (
        INSERT INTO ldc_comms.recipient_snapshot(
            recipient_snapshot_id, captured_at, selection_basis, announcement_edition_id, person_id
        )
        SELECT DISTINCT ON (person_id) gen_random_uuid(), v_now, kind, p_edition, person_id
        FROM grounds ORDER BY person_id, criterion_order
        RETURNING recipient_snapshot_id, person_id
    ), matches AS (
        INSERT INTO ldc_comms.recipient_match(recipient_snapshot_id, audience_criterion_id)
        SELECT DISTINCT r.recipient_snapshot_id, g.audience_criterion_id
        FROM recipients r JOIN grounds g USING (person_id) RETURNING *
    ), role_matches AS (
        INSERT INTO ldc_comms.recipient_role_match(recipient_snapshot_id, role_grant_id, audience_criterion_id)
        SELECT DISTINCT r.recipient_snapshot_id, g.role_grant_id, g.audience_criterion_id
        FROM recipients r JOIN grounds g USING (person_id)
        JOIN matches m ON m.recipient_snapshot_id = r.recipient_snapshot_id
                      AND m.audience_criterion_id = g.audience_criterion_id
        WHERE g.role_grant_id IS NOT NULL
    ), event_matches AS (
        INSERT INTO ldc_comms.recipient_event_match(recipient_snapshot_id, event_registration_id, audience_criterion_id)
        SELECT DISTINCT r.recipient_snapshot_id, g.event_registration_id, g.audience_criterion_id
        FROM recipients r JOIN grounds g USING (person_id)
        JOIN matches m ON m.recipient_snapshot_id = r.recipient_snapshot_id
                      AND m.audience_criterion_id = g.audience_criterion_id
        WHERE g.event_registration_id IS NOT NULL
    )
    SELECT count(*) INTO v_recipient_count FROM recipients;

    -- Archive any previously published active edition for the same announcement (exactly one active publication).
    SELECT announcement_edition_id INTO v_prior_pub
    FROM ldc_comms.announcement_edition
    WHERE announcement_id = v_edition.announcement_id
      AND release_stage = 'published'
      AND announcement_edition_id <> p_edition
    FOR UPDATE;
    IF v_prior_pub IS NOT NULL THEN
        UPDATE ldc_comms.announcement_edition
        SET release_stage = 'archived', archived_at = v_now, pinned = false
        WHERE announcement_edition_id = v_prior_pub;
    END IF;

    -- Invalidate any outstanding scheduled approvals/jobs for this announcement.
    UPDATE ldc_comms.announcement_schedule_approval
    SET invalidated_at = v_now
    WHERE announcement_edition_id IN (
        SELECT announcement_edition_id FROM ldc_comms.announcement_edition WHERE announcement_id = v_edition.announcement_id
    ) AND invalidated_at IS NULL;

    UPDATE ldc_ops.background_job j
    SET state = 'cancelled'
    FROM ldc_ops.transactional_outbox o
    WHERE o.intent_id = j.intent_id
      AND o.producer_module = 'communications'
      AND j.work_kind = 'announcement.publish.synthetic.v1'
      AND j.state IN ('queued', 'retry')
      AND (o.protected_payload::jsonb->>'announcement_id')::uuid = v_edition.announcement_id;

    v_hist := ldc_comms_api.resolve_historical_actor(
        p_publisher_person, 'comms.announcement.published', 'announcement_edition',
        p_edition, p_correlation, p_reason, 'communications.publish'
    );

    UPDATE ldc_comms.announcement_edition
    SET release_stage = 'published', published_at = v_now, published_by_actor_id = v_hist
    WHERE announcement_edition_id = p_edition;

    PERFORM ldc_comms_api.stage_announcement_notices(p_edition, v_now);

    v_intent := gen_random_uuid();
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload)
    VALUES (
        v_intent, 'communications', 'announcement.published', p_edition::text, v_now, 'pending',
        jsonb_build_object(
            'version', 1, 'kind', 'announcement.published', 'producer', 'communications',
            'effect_id', p_edition, 'resource_id', p_edition,
            'occurred_at', v_now, 'correlation_id', p_correlation
        )::text
    )
    ON CONFLICT (producer_module, event_kind, effect_ref) DO NOTHING;

    RETURN jsonb_build_object(
        'edition_id', p_edition,
        'announcement_id', v_edition.announcement_id,
        'release_stage', 'published',
        'published_at', v_now,
        'is_public', v_is_public,
        'recipient_count', v_recipient_count
    );
END;
$$;

-- Anonymous public announcement feed (no visitor enumeration, only cleared public editions).
CREATE FUNCTION ldc_comms_api.public_announcements(
    p_locale text, p_before timestamptz, p_before_id uuid, p_limit integer
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR ((p_before IS NULL) <> (p_before_id IS NULL)) THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;
    RETURN coalesce((
        SELECT jsonb_agg(to_jsonb(row_data) ORDER BY row_data.pinned DESC, row_data.published_at DESC, row_data.edition_id DESC)
        FROM (
            SELECT
                e.announcement_edition_id AS edition_id,
                e.announcement_id,
                e.release_stage,
                e.published_at,
                e.pinned,
                true AS is_public,
                ldc_comms_api.pick_translation(e.announcement_edition_id, p_locale) AS content,
                coalesce((
                    SELECT jsonb_agg(aa.media_asset_id ORDER BY aa.media_asset_id)
                    FROM ldc_comms.announcement_attachment aa
                    WHERE aa.announcement_edition_id = e.announcement_edition_id
                      AND ldc_comms_api.is_asset_cleared(aa.media_asset_id, true)
                ), '[]'::jsonb) AS attachments,
                NULL::boolean AS read
            FROM ldc_comms.announcement_edition e
            WHERE e.release_stage = 'published'
              AND e.archived_at IS NULL
              AND ldc_comms_api.edition_is_public(e.announcement_edition_id)
              AND ldc_comms_api.edition_attachments_cleared(e.announcement_edition_id, true)
              AND (p_before IS NULL OR (e.pinned, e.published_at, e.announcement_edition_id) < (
                  coalesce((
                      SELECT cursor_edition.pinned FROM ldc_comms.announcement_edition cursor_edition
                      WHERE cursor_edition.announcement_edition_id = p_before_id AND cursor_edition.published_at = p_before
                        AND cursor_edition.release_stage = 'published'
                        AND ldc_comms_api.edition_is_public(p_before_id)
                        AND ldc_comms_api.edition_attachments_cleared(p_before_id, true)
                  ), false), p_before, p_before_id
              ))
            ORDER BY e.pinned DESC, e.published_at DESC, e.announcement_edition_id DESC
            LIMIT p_limit + 1
        ) row_data
    ), '[]'::jsonb);
END;
$$;

-- Anonymous public announcement detail.
CREATE FUNCTION ldc_comms_api.public_announcement_detail(p_edition uuid, p_locale text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE v_item jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    SELECT jsonb_build_object(
        'edition_id', e.announcement_edition_id,
        'announcement_id', e.announcement_id,
        'release_stage', e.release_stage,
        'published_at', e.published_at,
        'pinned', e.pinned,
        'is_public', true,
        'content', ldc_comms_api.pick_translation(e.announcement_edition_id, p_locale),
        'attachments', coalesce((
            SELECT jsonb_agg(aa.media_asset_id ORDER BY aa.media_asset_id)
            FROM ldc_comms.announcement_attachment aa
            WHERE aa.announcement_edition_id = e.announcement_edition_id
              AND ldc_comms_api.is_asset_cleared(aa.media_asset_id, true)
        ), '[]'::jsonb),
        'read', NULL::boolean
    ) INTO v_item
    FROM ldc_comms.announcement_edition e
    WHERE e.announcement_edition_id = p_edition
      AND e.release_stage = 'published'
      AND e.archived_at IS NULL
      AND ldc_comms_api.edition_is_public(e.announcement_edition_id)
      AND ldc_comms_api.edition_attachments_cleared(e.announcement_edition_id, true);
    IF v_item IS NULL THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
    RETURN v_item;
END;
$$;

-- Main authenticated command router for announcements (FR-COM-001, FR-COM-002, FR-COM-003).
CREATE FUNCTION ldc_comms_api.announcement_command(
    p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person uuid;
    v_aal text := p_identity->>'aal';
    v_now timestamptz := clock_timestamp();
    v_key uuid;
    v_scope text;
    v_replayed uuid;
    v_ann_id uuid;
    v_edition_id uuid;
    v_src_edition uuid;
    v_edition ldc_comms.announcement_edition%ROWTYPE;
    v_hist uuid;
    v_tr jsonb;
    v_crit jsonb;
    v_crit_row ldc_comms.audience_criterion%ROWTYPE;
    v_crit_id uuid;
    v_order bigint := 0;
    v_role text;
    v_event uuid;
    v_asset uuid;
    v_sched timestamptz;
    v_approval_id uuid;
    v_intent_id uuid;
    v_job_id uuid;
    v_limit integer;
    v_before timestamptz;
    v_before_id uuid;
    v_locale text := coalesce(p_body->>'locale', 'en');
    v_is_public boolean;
    v_res jsonb;
    v_read boolean;
BEGIN
    IF p_correlation IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;

    -- Read operations use current_actor; write operations require valid_identity_command.
    IF p_operation IN ('list_feed', 'get_detail', 'check_attachment', 'list_staff', 'get_staff') THEN
        v_actor := ldc_comms_api.require_actor_read(p_identity);
    ELSE
        v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.' || p_operation);
    END IF;
    v_person := (v_actor->>'person_id')::uuid;

    -- ----- FEED & READS (FR-COM-003) -----
    IF p_operation = 'list_feed' THEN
        v_limit := least(100, greatest(1, coalesce((p_body->>'limit')::integer, 20)));
        v_before := (p_body->>'before')::timestamptz;
        v_before_id := (p_body->>'before_id')::uuid;
        IF (v_before IS NULL) <> (v_before_id IS NULL) THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;
        RETURN coalesce((
            SELECT jsonb_agg(to_jsonb(r) ORDER BY r.pinned DESC, r.published_at DESC, r.edition_id DESC)
            FROM (
                SELECT
                    e.announcement_edition_id AS edition_id,
                    e.announcement_id,
                    e.release_stage,
                    e.published_at,
                    e.pinned,
                    ldc_comms_api.edition_is_public(e.announcement_edition_id) AS is_public,
                    ldc_comms_api.pick_translation(e.announcement_edition_id, v_locale) AS content,
                    coalesce((
                        SELECT jsonb_agg(aa.media_asset_id ORDER BY aa.media_asset_id)
                        FROM ldc_comms.announcement_attachment aa
                        WHERE aa.announcement_edition_id = e.announcement_edition_id
                          AND ldc_comms_api.is_asset_cleared(
                              aa.media_asset_id, ldc_comms_api.edition_is_public(e.announcement_edition_id)
                          )
                    ), '[]'::jsonb) AS attachments,
                    coalesce(ar.read, false) AS read
                FROM ldc_comms.announcement_edition e
                LEFT JOIN ldc_comms.announcement_read ar
                    ON ar.announcement_edition_id = e.announcement_edition_id AND ar.person_id = v_person
                WHERE e.release_stage = 'published'
                  AND e.archived_at IS NULL
                  AND (
                      (ldc_comms_api.edition_is_public(e.announcement_edition_id)
                       AND ldc_comms_api.edition_attachments_cleared(e.announcement_edition_id, true))
                      OR (NOT ldc_comms_api.edition_is_public(e.announcement_edition_id)
                          AND ldc_comms_api.person_matches_original_edition(e.announcement_edition_id, v_person, v_now))
                  )
                  AND (p_body->>'unread_only' IS NULL OR (p_body->>'unread_only')::boolean IS FALSE OR coalesce(ar.read, false) IS FALSE)
                  AND (v_before IS NULL OR (e.pinned, e.published_at, e.announcement_edition_id) < (
                      coalesce((
                          SELECT cursor_edition.pinned FROM ldc_comms.announcement_edition cursor_edition
                          WHERE cursor_edition.announcement_edition_id = v_before_id AND cursor_edition.published_at = v_before
                            AND cursor_edition.release_stage = 'published' AND (
                                (ldc_comms_api.edition_is_public(v_before_id)
                                 AND ldc_comms_api.edition_attachments_cleared(v_before_id, true))
                                OR (NOT ldc_comms_api.edition_is_public(v_before_id)
                                    AND ldc_comms_api.person_matches_original_edition(v_before_id, v_person, v_now))
                            )
                      ), false), v_before, v_before_id
                  ))
                ORDER BY e.pinned DESC, e.published_at DESC, e.announcement_edition_id DESC
                LIMIT v_limit + 1
            ) r
        ), '[]'::jsonb);

    ELSIF p_operation = 'get_detail' THEN
        v_edition_id := (p_body->>'edition_id')::uuid;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition_id;
        IF NOT FOUND OR v_edition.release_stage <> 'published' OR v_edition.archived_at IS NOT NULL THEN
            PERFORM ldc_comms_api.raise_err('not_found');
        END IF;
        v_is_public := ldc_comms_api.edition_is_public(v_edition_id);
        IF v_is_public THEN
            IF NOT ldc_comms_api.edition_attachments_cleared(v_edition_id, true) THEN
                PERFORM ldc_comms_api.raise_err('not_found');
            END IF;
        ELSE
            IF NOT ldc_comms_api.person_matches_original_edition(v_edition_id, v_person, v_now) THEN
                RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
            END IF;
        END IF;
        SELECT jsonb_build_object(
            'edition_id', v_edition.announcement_edition_id,
            'announcement_id', v_edition.announcement_id,
            'release_stage', v_edition.release_stage,
            'published_at', v_edition.published_at,
            'pinned', v_edition.pinned,
            'is_public', v_is_public,
            'content', ldc_comms_api.pick_translation(v_edition_id, v_locale),
            'attachments', coalesce((
                SELECT jsonb_agg(aa.media_asset_id ORDER BY aa.media_asset_id)
                FROM ldc_comms.announcement_attachment aa
                WHERE aa.announcement_edition_id = v_edition_id
                  AND ldc_comms_api.is_asset_cleared(aa.media_asset_id, v_is_public)
            ), '[]'::jsonb),
            'read', coalesce((
                SELECT ar.read FROM ldc_comms.announcement_read ar
                WHERE ar.announcement_edition_id = v_edition_id AND ar.person_id = v_person
            ), false)
        ) INTO v_res;
        RETURN v_res;

    ELSIF p_operation = 'check_attachment' THEN
        v_edition_id := (p_body->>'edition_id')::uuid;
        v_asset := (p_body->>'asset_id')::uuid;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition_id;
        IF NOT FOUND OR v_edition.release_stage <> 'published' OR v_edition.archived_at IS NOT NULL THEN
            PERFORM ldc_comms_api.raise_err('not_found');
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM ldc_comms.announcement_attachment
            WHERE announcement_edition_id = v_edition_id AND media_asset_id = v_asset
        ) THEN
            PERFORM ldc_comms_api.raise_err('not_found');
        END IF;
        v_is_public := ldc_comms_api.edition_is_public(v_edition_id);
        IF NOT v_is_public AND NOT ldc_comms_api.person_matches_original_edition(v_edition_id, v_person, v_now) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        IF NOT ldc_comms_api.is_asset_cleared(v_asset, v_is_public) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'attachment_not_cleared';
        END IF;
        RETURN jsonb_build_object('edition_id', v_edition_id, 'asset_id', v_asset, 'authorized', true, 'storage_mode', 'synthetic');

    ELSIF p_operation = 'mark_read' THEN
        v_edition_id := (p_body->>'edition_id')::uuid;
        v_read := coalesce((p_body->>'read')::boolean, true);
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition_id;
        IF NOT FOUND OR v_edition.release_stage <> 'published' OR v_edition.archived_at IS NOT NULL THEN
            PERFORM ldc_comms_api.raise_err('not_found');
        END IF;
        v_is_public := ldc_comms_api.edition_is_public(v_edition_id);
        IF NOT v_is_public AND NOT ldc_comms_api.person_matches_original_edition(v_edition_id, v_person, v_now) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        INSERT INTO ldc_comms.announcement_read(announcement_read_id, read, changed_at, announcement_edition_id, person_id)
        VALUES (gen_random_uuid(), v_read, v_now, v_edition_id, v_person)
        ON CONFLICT (announcement_edition_id, person_id)
        DO UPDATE SET read = excluded.read, changed_at = CASE WHEN ldc_comms.announcement_read.read IS DISTINCT FROM excluded.read THEN excluded.changed_at ELSE ldc_comms.announcement_read.changed_at END;
        RETURN jsonb_build_object('edition_id', v_edition_id, 'read', v_read);
    END IF;

    -- ----- STAFF READS -----
    IF p_operation = 'list_staff' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.edit', 'edit', 'announcement')
           AND NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_limit := least(100, greatest(1, coalesce((p_body->>'limit')::integer, 20)));
        RETURN coalesce((
            SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC, r.edition_id DESC)
            FROM (
                SELECT
                    a.announcement_id,
                    a.editorial_title,
                    a.created_at,
                    e.announcement_edition_id AS edition_id,
                    e.release_stage,
                    e.scheduled_for,
                    e.published_at,
                    e.archived_at,
                    e.pinned,
                    ldc_comms_api.edition_is_public(e.announcement_edition_id) AS is_public,
                    ldc_comms_api.pick_translation(e.announcement_edition_id, v_locale) AS content,
                    (SELECT count(*) FROM ldc_comms.recipient_snapshot s WHERE s.announcement_edition_id = e.announcement_edition_id) AS recipient_count
                FROM ldc_comms.announcement a
                JOIN ldc_comms.announcement_edition e ON e.announcement_id = a.announcement_id
                WHERE (p_body->>'stage' IS NULL OR e.release_stage = p_body->>'stage')
                ORDER BY a.created_at DESC, e.announcement_edition_id DESC
                LIMIT v_limit
            ) r
        ), '[]'::jsonb);

    ELSIF p_operation = 'get_staff' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.edit', 'edit', 'announcement')
           AND NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_edition_id := (p_body->>'edition_id')::uuid;
        SELECT jsonb_build_object(
            'announcement_id', a.announcement_id,
            'editorial_title', a.editorial_title,
            'created_at', a.created_at,
            'edition_id', e.announcement_edition_id,
            'release_stage', e.release_stage,
            'scheduled_for', e.scheduled_for,
            'published_at', e.published_at,
            'archived_at', e.archived_at,
            'pinned', e.pinned,
            'translations', coalesce((
                SELECT jsonb_agg(jsonb_build_object(
                    'language', t.language_code,
                    'direction', CASE WHEN t.language_code = 'ar' THEN 'rtl' ELSE 'ltr' END,
                    'subject', t.subject, 'message', t.message
                ) ORDER BY t.language_code)
                FROM ldc_comms.announcement_translation t WHERE t.announcement_edition_id = e.announcement_edition_id
            ), '[]'::jsonb),
            'criteria', coalesce((
                SELECT jsonb_agg(jsonb_build_object(
                    'criterion_id', c.audience_criterion_id,
                    'kind', c.audience_kind,
                    'order', c.criterion_order,
                    'roles', coalesce((SELECT jsonb_agg(ar.role_id ORDER BY ar.role_id) FROM ldc_comms.audience_role ar WHERE ar.audience_criterion_id = c.audience_criterion_id), '[]'::jsonb),
                    'events', coalesce((SELECT jsonb_agg(ae.event_id ORDER BY ae.event_id) FROM ldc_comms.audience_event ae WHERE ae.audience_criterion_id = c.audience_criterion_id), '[]'::jsonb)
                ) ORDER BY c.criterion_order)
                FROM ldc_comms.audience_criterion c WHERE c.announcement_edition_id = e.announcement_edition_id
            ), '[]'::jsonb),
            'attachments', coalesce((
                SELECT jsonb_agg(aa.media_asset_id ORDER BY aa.media_asset_id)
                FROM ldc_comms.announcement_attachment aa WHERE aa.announcement_edition_id = e.announcement_edition_id
            ), '[]'::jsonb),
            'recipient_count', (SELECT count(*) FROM ldc_comms.recipient_snapshot s WHERE s.announcement_edition_id = e.announcement_edition_id)
        ) INTO v_res
        FROM ldc_comms.announcement_edition e
        JOIN ldc_comms.announcement a ON a.announcement_id = e.announcement_id
        WHERE e.announcement_edition_id = v_edition_id;
        IF v_res IS NULL THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        RETURN v_res;
    END IF;

    -- ----- STAFF WRITES (FR-COM-001, FR-COM-002) -----
    IF p_operation = 'create_draft' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.edit', 'edit', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_key := (p_body->>'idempotency_key')::uuid;
        v_scope := 'comms.announcement.create_draft.v1';
        v_replayed := ldc_service.completed_identity_request(v_scope, v_person, v_key, p_body);
        IF v_replayed IS NOT NULL THEN
            RETURN jsonb_build_object('edition_id', v_replayed, 'replayed', true);
        END IF;

        v_ann_id := gen_random_uuid();
        v_edition_id := gen_random_uuid();
        INSERT INTO ldc_comms.announcement(announcement_id, created_at, editorial_title)
        VALUES (v_ann_id, v_now, btrim(p_body->>'editorial_title'));

        INSERT INTO ldc_comms.announcement_edition(announcement_edition_id, release_stage, pinned, announcement_id)
        VALUES (v_edition_id, 'draft', coalesce((p_body->>'pinned')::boolean, false), v_ann_id);

        FOR v_tr IN SELECT * FROM jsonb_array_elements(coalesce(p_body->'translations', '[]'::jsonb)) LOOP
            INSERT INTO ldc_comms.announcement_translation(
                announcement_translation_id, subject, message, announcement_edition_id, language_code
            ) VALUES (
                gen_random_uuid(), btrim(v_tr->>'subject'), v_tr->>'message',
                v_edition_id, (v_tr->>'language')::ldc_shared.language_code
            );
        END LOOP;

        FOR v_crit IN SELECT * FROM jsonb_array_elements(coalesce(p_body->'criteria', '[]'::jsonb)) LOOP
            v_order := v_order + 1;
            v_crit_id := gen_random_uuid();
            INSERT INTO ldc_comms.audience_criterion(audience_criterion_id, audience_kind, announcement_edition_id, criterion_order)
            VALUES (v_crit_id, v_crit->>'kind', v_edition_id, v_order);
            IF v_crit->>'kind' = 'role' THEN
                FOR v_role IN SELECT value FROM jsonb_array_elements_text(coalesce(v_crit->'roles', '[]'::jsonb)) LOOP
                    IF NOT EXISTS (SELECT 1 FROM ldc_identity.role WHERE role_designation = v_role) THEN
                        PERFORM ldc_comms_api.raise_err('invalid_audience_role');
                    END IF;
                    INSERT INTO ldc_comms.audience_role(audience_criterion_id, role_id)
                    VALUES (v_crit_id, v_role) ON CONFLICT DO NOTHING;
                END LOOP;
            ELSIF v_crit->>'kind' = 'event_participants' THEN
                FOR v_event IN SELECT value::uuid FROM jsonb_array_elements_text(coalesce(v_crit->'events', '[]'::jsonb)) LOOP
                    IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event) THEN
                        PERFORM ldc_comms_api.raise_err('invalid_audience_event');
                    END IF;
                    INSERT INTO ldc_comms.audience_event(audience_criterion_id, event_id)
                    VALUES (v_crit_id, v_event) ON CONFLICT DO NOTHING;
                END LOOP;
            END IF;
        END LOOP;

        FOR v_asset IN SELECT value::uuid FROM jsonb_array_elements_text(coalesce(p_body->'attachments', '[]'::jsonb)) LOOP
            INSERT INTO ldc_comms.announcement_attachment(announcement_edition_id, media_asset_id)
            VALUES (v_edition_id, v_asset) ON CONFLICT DO NOTHING;
        END LOOP;

        PERFORM ldc_service.write_audit(v_person, 'comms.announcement.created', 'announcement_edition',
            v_edition_id, p_correlation, 'draft_created', 'communications.edit');
        PERFORM ldc_service.complete_identity_request(v_scope, v_person, v_key, p_body, v_edition_id);
        RETURN jsonb_build_object('announcement_id', v_ann_id, 'edition_id', v_edition_id, 'release_stage', 'draft', 'replayed', false);

    ELSIF p_operation = 'revise_draft' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.edit', 'edit', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_src_edition := (p_body->>'edition_id')::uuid;
        -- Lock parent announcement first for consistent TX-08 lock order.
        PERFORM 1 FROM ldc_comms.announcement a
        WHERE a.announcement_id = (SELECT e.announcement_id FROM ldc_comms.announcement_edition e WHERE e.announcement_edition_id = v_src_edition)
        FOR UPDATE;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_src_edition FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;

        -- Immutable approved/scheduled/published editions (and draft criteria/attachment changes,
        -- since ldc_comms_owner holds no DELETE grants) fork into a fresh draft edition.
        -- Replacing a scheduled edition invalidates its previous approval and queued jobs.
        IF p_body ? 'editorial_title' THEN
            UPDATE ldc_comms.announcement SET editorial_title = btrim(p_body->>'editorial_title')
            WHERE announcement_id = v_edition.announcement_id;
        END IF;
        IF v_edition.release_stage = 'draft' AND NOT (p_body ? 'criteria') AND NOT (p_body ? 'attachments')
           AND NOT coalesce((p_body->>'replace_translations')::boolean, false) THEN
            v_edition_id := v_edition.announcement_edition_id;
            IF p_body ? 'pinned' THEN
                UPDATE ldc_comms.announcement_edition SET pinned = (p_body->>'pinned')::boolean
                WHERE announcement_edition_id = v_edition_id;
            END IF;
            FOR v_tr IN SELECT * FROM jsonb_array_elements(coalesce(p_body->'translations', '[]'::jsonb)) LOOP
                INSERT INTO ldc_comms.announcement_translation(
                    announcement_translation_id, subject, message, announcement_edition_id, language_code
                ) VALUES (
                    gen_random_uuid(), btrim(v_tr->>'subject'), v_tr->>'message',
                    v_edition_id, (v_tr->>'language')::ldc_shared.language_code
                )
                ON CONFLICT (announcement_edition_id, language_code)
                DO UPDATE SET subject = excluded.subject, message = excluded.message;
            END LOOP;
        ELSE
            -- Create a NEW draft edition under the same announcement, leaving the prior edition immutable.
            v_edition_id := gen_random_uuid();
            IF v_edition.release_stage = 'scheduled' THEN
                UPDATE ldc_comms.announcement_schedule_approval
                SET invalidated_at = v_now
                WHERE announcement_edition_id = v_src_edition AND invalidated_at IS NULL;
                UPDATE ldc_ops.background_job j
                SET state = 'cancelled'
                FROM ldc_ops.transactional_outbox o
                WHERE o.intent_id = j.intent_id
                  AND o.producer_module = 'communications'
                  AND j.work_kind = 'announcement.publish.synthetic.v1'
                  AND j.state IN ('queued', 'retry')
                  AND (o.protected_payload::jsonb->>'edition_id')::uuid = v_src_edition;
            END IF;

            INSERT INTO ldc_comms.announcement_edition(announcement_edition_id, release_stage, pinned, announcement_id)
            VALUES (v_edition_id, 'draft', coalesce((p_body->>'pinned')::boolean, v_edition.pinned), v_edition.announcement_id);

            -- Copy prior translations then overlay supplied updates.
            INSERT INTO ldc_comms.announcement_translation(announcement_translation_id, subject, message, announcement_edition_id, language_code)
            SELECT gen_random_uuid(), subject, message, v_edition_id, language_code
            FROM ldc_comms.announcement_translation WHERE announcement_edition_id = v_src_edition
              AND NOT coalesce((p_body->>'replace_translations')::boolean, false);

            FOR v_tr IN SELECT * FROM jsonb_array_elements(coalesce(p_body->'translations', '[]'::jsonb)) LOOP
                INSERT INTO ldc_comms.announcement_translation(
                    announcement_translation_id, subject, message, announcement_edition_id, language_code
                ) VALUES (
                    gen_random_uuid(), btrim(v_tr->>'subject'), v_tr->>'message',
                    v_edition_id, (v_tr->>'language')::ldc_shared.language_code
                )
                ON CONFLICT (announcement_edition_id, language_code)
                DO UPDATE SET subject = excluded.subject, message = excluded.message;
            END LOOP;

            -- Copy prior criteria and attachments unless new ones are specified.
            IF NOT (p_body ? 'criteria') THEN
                FOR v_crit_row IN
                    SELECT * FROM ldc_comms.audience_criterion WHERE announcement_edition_id = v_src_edition ORDER BY criterion_order
                LOOP
                    v_crit_id := gen_random_uuid();
                    INSERT INTO ldc_comms.audience_criterion(audience_criterion_id, audience_kind, announcement_edition_id, criterion_order)
                    VALUES (v_crit_id, v_crit_row.audience_kind, v_edition_id, v_crit_row.criterion_order);
                    INSERT INTO ldc_comms.audience_role(audience_criterion_id, role_id)
                    SELECT v_crit_id, role_id FROM ldc_comms.audience_role WHERE audience_criterion_id = v_crit_row.audience_criterion_id;
                    INSERT INTO ldc_comms.audience_event(audience_criterion_id, event_id)
                    SELECT v_crit_id, event_id FROM ldc_comms.audience_event WHERE audience_criterion_id = v_crit_row.audience_criterion_id;
                END LOOP;
            END IF;
            IF NOT (p_body ? 'attachments') THEN
                INSERT INTO ldc_comms.announcement_attachment(announcement_edition_id, media_asset_id)
                SELECT v_edition_id, media_asset_id FROM ldc_comms.announcement_attachment WHERE announcement_edition_id = v_src_edition;
            END IF;
        END IF;

        IF p_body ? 'criteria' AND v_edition_id <> v_src_edition THEN
            FOR v_crit IN SELECT * FROM jsonb_array_elements(p_body->'criteria') LOOP
                v_order := v_order + 1;
                v_crit_id := gen_random_uuid();
                INSERT INTO ldc_comms.audience_criterion(audience_criterion_id, audience_kind, announcement_edition_id, criterion_order)
                VALUES (v_crit_id, v_crit->>'kind', v_edition_id, v_order);
                IF v_crit->>'kind' = 'role' THEN
                    FOR v_role IN SELECT value FROM jsonb_array_elements_text(coalesce(v_crit->'roles', '[]'::jsonb)) LOOP
                        IF NOT EXISTS (SELECT 1 FROM ldc_identity.role WHERE role_designation = v_role) THEN
                            PERFORM ldc_comms_api.raise_err('invalid_audience_role');
                        END IF;
                        INSERT INTO ldc_comms.audience_role(audience_criterion_id, role_id)
                        VALUES (v_crit_id, v_role) ON CONFLICT DO NOTHING;
                    END LOOP;
                ELSIF v_crit->>'kind' = 'event_participants' THEN
                    FOR v_event IN SELECT value::uuid FROM jsonb_array_elements_text(coalesce(v_crit->'events', '[]'::jsonb)) LOOP
                        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event) THEN
                            PERFORM ldc_comms_api.raise_err('invalid_audience_event');
                        END IF;
                        INSERT INTO ldc_comms.audience_event(audience_criterion_id, event_id)
                        VALUES (v_crit_id, v_event) ON CONFLICT DO NOTHING;
                    END LOOP;
                END IF;
            END LOOP;
        END IF;

        IF p_body ? 'attachments' AND v_edition_id <> v_src_edition THEN
            FOR v_asset IN SELECT value::uuid FROM jsonb_array_elements_text(p_body->'attachments') LOOP
                INSERT INTO ldc_comms.announcement_attachment(announcement_edition_id, media_asset_id)
                VALUES (v_edition_id, v_asset) ON CONFLICT DO NOTHING;
            END LOOP;
        END IF;

        PERFORM ldc_service.write_audit(v_person, 'comms.announcement.revised', 'announcement_edition',
            v_edition_id, p_correlation, 'draft_revised', 'communications.edit');
        RETURN jsonb_build_object('announcement_id', v_edition.announcement_id, 'edition_id', v_edition_id, 'release_stage', 'draft');

    ELSIF p_operation = 'copy' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.edit', 'edit', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_src_edition := (p_body->>'edition_id')::uuid;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_src_edition;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;

        v_ann_id := gen_random_uuid();
        v_edition_id := gen_random_uuid();
        INSERT INTO ldc_comms.announcement(announcement_id, created_at, editorial_title)
        SELECT v_ann_id, v_now, coalesce(nullif(btrim(p_body->>'editorial_title'), ''), editorial_title || ' (Copy)')
        FROM ldc_comms.announcement WHERE announcement_id = v_edition.announcement_id;
        INSERT INTO ldc_comms.announcement_edition(announcement_edition_id, release_stage, pinned, announcement_id)
        VALUES (v_edition_id, 'draft', false, v_ann_id);
        INSERT INTO ldc_comms.announcement_translation(announcement_translation_id, subject, message, announcement_edition_id, language_code)
        SELECT gen_random_uuid(), subject, message, v_edition_id, language_code
        FROM ldc_comms.announcement_translation WHERE announcement_edition_id = v_src_edition;
        FOR v_crit_row IN SELECT * FROM ldc_comms.audience_criterion WHERE announcement_edition_id = v_src_edition ORDER BY criterion_order LOOP
            v_crit_id := gen_random_uuid();
            INSERT INTO ldc_comms.audience_criterion(audience_criterion_id, audience_kind, announcement_edition_id, criterion_order)
            VALUES (v_crit_id, v_crit_row.audience_kind, v_edition_id, v_crit_row.criterion_order);
            INSERT INTO ldc_comms.audience_role(audience_criterion_id, role_id)
            SELECT v_crit_id, role_id FROM ldc_comms.audience_role WHERE audience_criterion_id = v_crit_row.audience_criterion_id;
            INSERT INTO ldc_comms.audience_event(audience_criterion_id, event_id)
            SELECT v_crit_id, event_id FROM ldc_comms.audience_event WHERE audience_criterion_id = v_crit_row.audience_criterion_id;
        END LOOP;
        INSERT INTO ldc_comms.announcement_attachment(announcement_edition_id, media_asset_id)
        SELECT v_edition_id, media_asset_id FROM ldc_comms.announcement_attachment WHERE announcement_edition_id = v_src_edition;
        PERFORM ldc_service.write_audit(v_person, 'comms.announcement.copied', 'announcement_edition',
            v_edition_id, p_correlation, 'draft_copied', 'communications.edit');
        RETURN jsonb_build_object('announcement_id', v_ann_id, 'edition_id', v_edition_id, 'release_stage', 'draft');

    ELSIF p_operation = 'set_pin' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_edition_id := (p_body->>'edition_id')::uuid;
        UPDATE ldc_comms.announcement_edition SET pinned = (p_body->>'pinned')::boolean
        WHERE announcement_edition_id = v_edition_id AND release_stage IN ('draft', 'published')
        RETURNING * INTO v_edition;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        PERFORM ldc_service.write_audit(v_person, 'comms.announcement.pinned', 'announcement_edition',
            v_edition_id, p_correlation, CASE WHEN v_edition.pinned THEN 'pinned' ELSE 'unpinned' END, 'communications.publish');
        RETURN jsonb_build_object('edition_id', v_edition_id, 'pinned', v_edition.pinned);

    ELSIF p_operation = 'archive' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_edition_id := (p_body->>'edition_id')::uuid;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition_id FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        IF v_edition.release_stage = 'archived' THEN
            RETURN jsonb_build_object('edition_id', v_edition_id, 'release_stage', 'archived', 'archived_at', v_edition.archived_at);
        END IF;
        UPDATE ldc_comms.announcement_schedule_approval SET invalidated_at = v_now
        WHERE announcement_edition_id = v_edition_id AND invalidated_at IS NULL;
        UPDATE ldc_ops.background_job j SET state = 'cancelled'
        FROM ldc_ops.transactional_outbox o
        WHERE o.intent_id = j.intent_id AND o.producer_module = 'communications'
          AND j.work_kind = 'announcement.publish.synthetic.v1' AND j.state IN ('queued', 'retry')
          AND (o.protected_payload::jsonb->>'edition_id')::uuid = v_edition_id;
        UPDATE ldc_comms.announcement_edition
        SET release_stage = 'archived', archived_at = v_now, pinned = false
        WHERE announcement_edition_id = v_edition_id;
        PERFORM ldc_service.write_audit(v_person, 'comms.announcement.archived', 'announcement_edition',
            v_edition_id, p_correlation, 'archived', 'communications.publish');
        RETURN jsonb_build_object('edition_id', v_edition_id, 'release_stage', 'archived', 'archived_at', v_now);

    ELSIF p_operation = 'approve_schedule' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_key := (p_body->>'idempotency_key')::uuid;
        v_scope := 'comms.announcement.schedule.v1';
        v_replayed := ldc_service.completed_identity_request(v_scope, v_person, v_key, p_body);
        IF v_replayed IS NOT NULL THEN
            RETURN jsonb_build_object('approval_id', v_replayed, 'replayed', true);
        END IF;

        v_edition_id := (p_body->>'edition_id')::uuid;
        v_sched := (p_body->>'scheduled_for')::timestamptz;
        IF v_sched IS NULL OR v_sched <= v_now THEN PERFORM ldc_comms_api.raise_err('invalid_schedule_time'); END IF;

        PERFORM 1 FROM ldc_comms.announcement a
        WHERE a.announcement_id = (
            SELECT e.announcement_id FROM ldc_comms.announcement_edition e WHERE e.announcement_edition_id = v_edition_id
        ) FOR UPDATE;
        SELECT * INTO v_edition FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition_id FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        IF v_edition.release_stage NOT IN ('draft', 'scheduled') THEN
            PERFORM ldc_comms_api.raise_err('edition_immutable');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_comms.announcement_translation WHERE announcement_edition_id = v_edition_id) THEN
            PERFORM ldc_comms_api.raise_err('translation_required');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_comms.audience_criterion WHERE announcement_edition_id = v_edition_id) THEN
            PERFORM ldc_comms_api.raise_err('audience_required');
        END IF;
        v_is_public := ldc_comms_api.edition_is_public(v_edition_id);
        IF NOT ldc_comms_api.edition_attachments_cleared(v_edition_id, v_is_public) THEN
            PERFORM ldc_comms_api.raise_err('attachment_not_cleared');
        END IF;

        -- Invalidate prior approvals & jobs for this announcement (fresh approval on replacement).
        UPDATE ldc_comms.announcement_schedule_approval SET invalidated_at = v_now
        WHERE announcement_edition_id IN (
            SELECT announcement_edition_id FROM ldc_comms.announcement_edition WHERE announcement_id = v_edition.announcement_id
        ) AND invalidated_at IS NULL;
        UPDATE ldc_ops.background_job j SET state = 'cancelled'
        FROM ldc_ops.transactional_outbox o
        WHERE o.intent_id = j.intent_id AND o.producer_module = 'communications'
          AND j.work_kind = 'announcement.publish.synthetic.v1' AND j.state IN ('queued', 'retry')
          AND (o.protected_payload::jsonb->>'announcement_id')::uuid = v_edition.announcement_id;

        v_hist := ldc_comms_api.resolve_historical_actor(
            v_person, 'comms.announcement.scheduled', 'announcement_edition',
            v_edition_id, p_correlation, 'schedule_approved', 'communications.publish'
        );
        v_approval_id := gen_random_uuid();
        INSERT INTO ldc_comms.announcement_schedule_approval(
            announcement_schedule_approval_id, announcement_edition_id, approver_actor_id, approved_at, scheduled_for
        ) VALUES (v_approval_id, v_edition_id, v_hist, v_now, v_sched);

        UPDATE ldc_comms.announcement_edition
        SET release_stage = 'scheduled', scheduled_for = v_sched
        WHERE announcement_edition_id = v_edition_id;

        v_intent_id := gen_random_uuid();
        v_job_id := gen_random_uuid();
        INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload)
        VALUES (
            v_intent_id, 'communications', 'announcement.publish.synthetic.v1', v_approval_id::text, v_now, 'pending',
            jsonb_build_object(
                'version', 1, 'announcement_id', v_edition.announcement_id,
                'edition_id', v_edition_id, 'approval_id', v_approval_id,
                'approver_person_id', v_person, 'correlation_id', p_correlation
            )::text
        );
        INSERT INTO ldc_ops.background_job(job_id, intent_id, work_kind, eligible_at, state, attempt_limit)
        VALUES (v_job_id, v_intent_id, 'announcement.publish.synthetic.v1', v_sched, 'queued', 5);

        PERFORM ldc_service.complete_identity_request(v_scope, v_person, v_key, p_body, v_approval_id);
        RETURN jsonb_build_object(
            'approval_id', v_approval_id, 'edition_id', v_edition_id,
            'job_id', v_job_id, 'scheduled_for', v_sched, 'release_stage', 'scheduled', 'replayed', false
        );

    ELSIF p_operation = 'publish' THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'communications.publish', 'publish', 'announcement') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        v_key := (p_body->>'idempotency_key')::uuid;
        v_scope := 'comms.announcement.publish.v1';
        v_edition_id := (p_body->>'edition_id')::uuid;
        v_replayed := ldc_service.completed_identity_request(v_scope, v_person, v_key, p_body);
        IF v_replayed IS NOT NULL THEN
            RETURN jsonb_build_object('edition_id', v_replayed, 'release_stage', 'published', 'replayed', true);
        END IF;
        v_res := ldc_comms_api.publish_edition_internal(v_edition_id, v_person, p_correlation, 'published_now');
        PERFORM ldc_service.complete_identity_request(v_scope, v_person, v_key, p_body, v_edition_id);
        RETURN v_res || jsonb_build_object('replayed', false);
    END IF;

    PERFORM ldc_comms_api.raise_err('invalid_operation', '22023');
    RETURN NULL;
END;
$$;

-- Worker: claim any due C-owned synthetic job using SKIP LOCKED and bounded leases.
CREATE FUNCTION ldc_comms_api.claim_job(p_lease_seconds integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_job ldc_ops.background_job%ROWTYPE;
    v_now timestamptz;
    v_gen bigint;
    v_lease uuid;
    v_payload jsonb;
BEGIN
    IF NOT ldc_comms_api.fixture_enabled('https://auth.fixture.invalid/auth/v1') THEN
        RETURN NULL;
    END IF;
    IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 1 AND 300 THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;
    FOR v_job IN
        SELECT j.* FROM ldc_ops.background_job j
        JOIN ldc_ops.transactional_outbox o ON o.intent_id = j.intent_id
        WHERE o.producer_module = 'communications'
          AND j.work_kind IN (
              'announcement.publish.synthetic.v1',
              'notification.comms.synthetic.v1',
              'reminder.synthetic.v1',
              'comms.reply.synthetic.v1'
          )
          AND (
              (j.state IN ('queued', 'retry') AND j.eligible_at <= clock_timestamp())
              OR (j.state = 'running' AND NOT EXISTS (
                  SELECT 1 FROM ldc_ops.worker_lease l
                  WHERE l.job_id = j.job_id AND l.released_at IS NULL AND l.expires_at > clock_timestamp()
              ))
          )
        ORDER BY j.eligible_at, j.job_id
        LIMIT 32 FOR UPDATE OF j SKIP LOCKED
    LOOP
        v_now := clock_timestamp();
        -- Read leases in a new statement after obtaining the job row lock.
        IF EXISTS (
            SELECT 1 FROM ldc_ops.worker_lease WHERE job_id = v_job.job_id
              AND released_at IS NULL AND expires_at > v_now
        ) THEN CONTINUE; END IF;
        IF ldc_comms_api.recover_interrupted_dispatch(v_job.job_id, v_now) THEN CONTINUE; END IF;
        SELECT protected_payload::jsonb INTO v_payload FROM ldc_ops.transactional_outbox WHERE intent_id = v_job.intent_id;
        SELECT coalesce(max(attempt_number), 0) + 1 INTO v_gen FROM ldc_ops.job_attempt WHERE job_id = v_job.job_id;
        UPDATE ldc_ops.worker_lease SET released_at = v_now WHERE job_id = v_job.job_id AND released_at IS NULL;
        UPDATE ldc_ops.job_attempt SET outcome = 'abandoned', finished_at = v_now WHERE job_id = v_job.job_id AND finished_at IS NULL;
        IF v_gen > v_job.attempt_limit THEN
            UPDATE ldc_ops.background_job SET state = 'failed' WHERE job_id = v_job.job_id;
            UPDATE ldc_ops.transactional_outbox SET state = 'failed' WHERE intent_id = v_job.intent_id;
            CONTINUE;
        END IF;
        v_lease := gen_random_uuid();
        INSERT INTO ldc_ops.worker_lease(lease_id, job_id, lease_generation, worker_ref, acquired_at, expires_at)
        VALUES (v_lease, v_job.job_id, v_gen, session_user, v_now, v_now + make_interval(secs => p_lease_seconds));
        INSERT INTO ldc_ops.job_attempt(attempt_id, job_id, attempt_number, started_at, outcome)
        VALUES (gen_random_uuid(), v_job.job_id, v_gen, v_now, 'running');
        UPDATE ldc_ops.background_job SET state = 'running' WHERE job_id = v_job.job_id;
        RETURN jsonb_strip_nulls(jsonb_build_object(
            'job_id', v_job.job_id,
            'lease_id', v_lease,
            'attempt', v_gen,
            'kind', v_job.work_kind,
            'version', coalesce(v_payload->'version', '1'::jsonb),
            'edition_id', v_payload->'edition_id',
            'approval_id', v_payload->'approval_id',
            'delivery_id', v_payload->'delivery_id',
            'attempt_id', v_payload->'attempt_id'
        ));
    END LOOP;
    RETURN NULL;
END;
$$;

-- Worker: execute a scheduled announcement publish only if approval is still valid,
-- edition is still scheduled, publisher still authorized, and attachments still cleared.
CREATE FUNCTION ldc_comms_api.execute_scheduled_publish(p_job uuid, p_lease uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_payload jsonb;
    v_approval ldc_comms.announcement_schedule_approval%ROWTYPE;
    v_edition ldc_comms.announcement_edition%ROWTYPE;
    v_approver_person uuid;
    v_now timestamptz := clock_timestamp();
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    SELECT o.protected_payload::jsonb INTO v_payload
    FROM ldc_ops.background_job j
    JOIN ldc_ops.worker_lease l ON l.job_id = j.job_id
    JOIN ldc_ops.transactional_outbox o ON o.intent_id = j.intent_id
    WHERE j.job_id = p_job AND j.state = 'running' AND j.work_kind = 'announcement.publish.synthetic.v1'
      AND l.lease_id = p_lease AND l.worker_ref = session_user AND l.released_at IS NULL AND l.expires_at > v_now;
    IF v_payload IS NULL THEN RETURN 'suppressed'; END IF;

    PERFORM 1 FROM ldc_comms.announcement WHERE announcement_id = (v_payload->>'announcement_id')::uuid
    FOR UPDATE;
    SELECT * INTO v_edition FROM ldc_comms.announcement_edition
    WHERE announcement_edition_id = (v_payload->>'edition_id')::uuid FOR UPDATE;
    IF NOT FOUND THEN RETURN 'suppressed'; END IF;
    SELECT * INTO v_approval FROM ldc_comms.announcement_schedule_approval
    WHERE announcement_schedule_approval_id = (v_payload->>'approval_id')::uuid FOR UPDATE;
    v_now := clock_timestamp();
    IF NOT FOUND OR v_approval.announcement_edition_id <> v_edition.announcement_edition_id
       OR v_approval.invalidated_at IS NOT NULL OR v_approval.scheduled_for > v_now OR NOT EXISTS (
        SELECT 1 FROM ldc_ops.worker_lease
        WHERE lease_id = p_lease AND job_id = p_job AND worker_ref = session_user
          AND released_at IS NULL AND expires_at > v_now
    ) THEN
        RETURN 'suppressed';
    END IF;
    IF v_edition.release_stage <> 'scheduled' OR v_edition.scheduled_for IS DISTINCT FROM v_approval.scheduled_for THEN
        RETURN 'suppressed';
    END IF;

    v_approver_person := (v_payload->>'approver_person_id')::uuid;
    -- Recheck publisher account availability & current live communications.publish grant.
    IF ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', v_approver_person, v_now) IS NOT TRUE THEN
        RETURN 'suppressed';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM ldc_access.announcement_identity_matches_v1(true, false, ARRAY[]::text[], v_approver_person)
        WHERE verified_match
    ) THEN RETURN 'suppressed'; END IF;
    IF NOT EXISTS (
        SELECT 1 FROM ldc_identity.role_grant rg
        JOIN ldc_identity.role_permission rp ON rp.role_designation = rg.role_id
        JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
        WHERE rg.person_id = v_approver_person
          AND rg.granted_at <= v_now AND rg.starts_at <= v_now AND rg.revoked_at IS NULL
          AND (rg.ends_at IS NULL OR v_now < rg.ends_at)
          AND rp.effective_from <= v_now AND (rp.effective_until IS NULL OR v_now < rp.effective_until)
          AND p.permission_designation = 'communications.publish'
          AND p.permitted_operation = 'publish'
          AND p.resource_scope = 'announcement'
    ) THEN
        RETURN 'suppressed';
    END IF;

    PERFORM ldc_comms_api.publish_edition_internal(
        v_edition.announcement_edition_id, v_approver_person,
        coalesce((v_payload->>'correlation_id')::uuid, gen_random_uuid()),
        'scheduled_publish'
    );
    RETURN 'succeeded';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLERRM IN ('attachment_not_cleared', 'edition_immutable', 'translation_required', 'audience_required', 'invalid_audience_role', 'invalid_audience_event') THEN
            RETURN 'suppressed';
        END IF;
        RAISE;
END;
$$;

-- Note: grant narrow read on role_permission & permission for scheduled publisher recheck.
RESET ROLE;
GRANT SELECT (role_designation, permission_designation, effective_from, effective_until)
    ON ldc_identity.role_permission TO ldc_comms_owner;
GRANT SELECT (permission_designation, permitted_operation, resource_scope)
    ON ldc_identity.permission TO ldc_comms_owner;
CREATE POLICY comms_api_select ON ldc_identity.role_permission FOR SELECT TO ldc_comms_owner USING (true);
CREATE POLICY comms_api_select ON ldc_identity.permission FOR SELECT TO ldc_comms_owner USING (true);

SET LOCAL ROLE ldc_comms_owner;
GRANT EXECUTE ON FUNCTION
    ldc_comms_api.public_announcements(text, timestamptz, uuid, integer),
    ldc_comms_api.public_announcement_detail(uuid, text),
    ldc_comms_api.announcement_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.claim_job(integer),
    ldc_comms_api.execute_scheduled_publish(uuid, uuid)
TO ldc_worker_runtime;
RESET ROLE;
