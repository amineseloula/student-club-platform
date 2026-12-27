-- Work Package C (052): Event reminders (FR-COM-007, C11/C12).
-- Default offsets: 24h (86400s) and 1h (3600s) before event start (UTC stored; Africa/Algiers interpreted at edge).
-- Invalidation on reschedule, registration change, or whole-event cancellation prevents stale dispatch.
SET LOCAL search_path = pg_catalog;

GRANT SELECT, INSERT, UPDATE ON
    ldc_comms.reminder_rule,
    ldc_comms.reminder_occurrence
TO ldc_comms_owner;
GRANT SELECT (event_schedule_id, event_id, start, finish, effective_from)
    ON ldc_event.event_schedule TO ldc_comms_owner;
GRANT SELECT (event_schedule_id)
    ON ldc_event.event_registration TO ldc_comms_owner;

CREATE POLICY comms_api_select ON ldc_comms.reminder_rule FOR SELECT TO ldc_comms_owner USING (true);
CREATE POLICY comms_api_insert ON ldc_comms.reminder_rule FOR INSERT TO ldc_comms_owner WITH CHECK (true);
CREATE POLICY comms_api_update ON ldc_comms.reminder_rule FOR UPDATE TO ldc_comms_owner USING (true) WITH CHECK (true);

CREATE POLICY comms_api_select ON ldc_comms.reminder_occurrence FOR SELECT TO ldc_comms_owner USING (true);
CREATE POLICY comms_api_insert ON ldc_comms.reminder_occurrence FOR INSERT TO ldc_comms_owner WITH CHECK (true);
CREATE POLICY comms_api_update ON ldc_comms.reminder_occurrence FOR UPDATE TO ldc_comms_owner USING (true) WITH CHECK (true);

CREATE POLICY comms_api_select ON ldc_event.event_schedule FOR SELECT TO ldc_comms_owner USING (true);

ALTER TABLE ldc_comms.reminder_occurrence
    ADD COLUMN schedule_start timestamptz,
    ADD COLUMN schedule_effective_from timestamptz,
    ADD COLUMN due_at timestamptz,
    ADD COLUMN invalidated_at timestamptz,
    DROP CONSTRAINT ak_c12_1,
    ADD CONSTRAINT ck_c12_standing CHECK (
        reminder_standing IN ('scheduled', 'delivered', 'superseded', 'cancelled', 'suppressed', 'uncertain')
    );

CREATE UNIQUE INDEX uk_comms_reminder_revision
    ON ldc_comms.reminder_occurrence (reminder_rule_id, event_registration_id, schedule_start, schedule_effective_from)
    WHERE reminder_standing IN ('scheduled', 'delivered', 'suppressed', 'uncertain');

CREATE UNIQUE INDEX uk_comms_rule_schedule_offset
    ON ldc_comms.reminder_rule (event_schedule_id, advance_interval);

SET LOCAL ROLE ldc_comms_owner;

-- Verify a reminder occurrence is still valid right before delivery.
CREATE FUNCTION ldc_comms_api.reminder_occurrence_valid(
    p_occurrence uuid, p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1
        FROM ldc_comms.reminder_occurrence ro
        JOIN ldc_comms.reminder_rule rr ON rr.reminder_rule_id = ro.reminder_rule_id
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = rr.event_schedule_id
        JOIN ldc_event.event e ON e.event_id = es.event_id
        JOIN ldc_event.event_registration er ON er.event_registration_id = ro.event_registration_id
        WHERE ro.reminder_occurrence_id = p_occurrence
          AND ro.reminder_standing IN ('scheduled', 'delivered', 'uncertain')
          AND ro.invalidated_at IS NULL
          AND rr.enabled IS TRUE
          AND e.cancelled_at IS NULL
          AND er.registration_standing = 'confirmed'
          AND er.confirmed_at IS NOT NULL
          AND er.cancelled_at IS NULL
          AND er.event_id = es.event_id
          AND er.event_schedule_id = es.event_schedule_id
          AND ro.schedule_start = es.start AND ro.schedule_effective_from = es.effective_from
          AND ro.due_at <= p_at
          AND es.start > p_at
    )
$$;

-- Extend eligible_delivery so reminder-linked notifications recheck current event/schedule/registration state.
CREATE OR REPLACE FUNCTION ldc_comms_api.eligible_delivery(
    p_delivery uuid, p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE
    v_row record;
    v_edition uuid;
BEGIN
    SELECT d.notification_delivery_id, d.channel, n.person_id, n.template_edition_id,
           n.recipient_snapshot_id, n.reminder_occurrence_id, t.essential
    INTO v_row
    FROM ldc_comms.notification_delivery d
    JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
    JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id = n.template_edition_id
    WHERE d.notification_delivery_id = p_delivery;
    IF NOT FOUND THEN RETURN false; END IF;

    IF ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', v_row.person_id, p_at) IS NOT TRUE THEN
        RETURN false;
    END IF;

    IF v_row.reminder_occurrence_id IS NOT NULL
       AND NOT ldc_comms_api.reminder_occurrence_valid(v_row.reminder_occurrence_id, p_at) THEN
        RETURN false;
    END IF;

    IF v_row.recipient_snapshot_id IS NOT NULL THEN
        SELECT s.announcement_edition_id INTO v_edition
        FROM ldc_comms.recipient_snapshot s WHERE s.recipient_snapshot_id = v_row.recipient_snapshot_id;
        IF NOT EXISTS (
            SELECT 1 FROM ldc_comms.announcement_edition WHERE announcement_edition_id = v_edition
              AND release_stage = 'published' AND archived_at IS NULL
        ) OR NOT ldc_comms_api.person_matches_original_edition(v_edition, v_row.person_id, p_at) THEN
            RETURN false;
        END IF;
    END IF;

    IF NOT v_row.essential AND NOT ldc_comms_api.preference_enabled(v_row.person_id, v_row.template_edition_id, v_row.channel, p_at) THEN
        RETURN false;
    END IF;
    RETURN true;
END;
$$;

-- Cancel reminder occurrences & pending jobs for a given set of reminder_rule IDs.
CREATE FUNCTION ldc_comms_api.cancel_reminder_occurrences(p_occurrences uuid[], p_new_standing text)
RETURNS integer LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_count integer := 0;
BEGIN
    -- Match worker completion's job-before-occurrence lock order, including
    -- claimed jobs that still need to recheck eligibility before capture.
    PERFORM 1 FROM ldc_ops.background_job j
    JOIN ldc_ops.transactional_outbox o USING (intent_id)
    JOIN ldc_comms.notification_delivery d ON d.notification_delivery_id = (o.protected_payload::jsonb->>'delivery_id')::uuid
    JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
    WHERE j.work_kind = 'reminder.synthetic.v1' AND j.state IN ('queued', 'retry', 'running')
      AND n.reminder_occurrence_id = ANY(p_occurrences)
    ORDER BY j.job_id FOR UPDATE OF j;

    SELECT count(*) INTO v_count FROM ldc_comms.reminder_occurrence
    WHERE reminder_occurrence_id = ANY(p_occurrences) AND reminder_standing = 'scheduled';
    UPDATE ldc_comms.reminder_occurrence SET invalidated_at = clock_timestamp(),
        reminder_standing = CASE WHEN reminder_standing = 'scheduled' THEN p_new_standing ELSE reminder_standing END
    WHERE reminder_occurrence_id = ANY(p_occurrences) AND invalidated_at IS NULL;

    WITH cancelled AS (
        UPDATE ldc_ops.background_job j SET state = 'cancelled'
        FROM ldc_ops.transactional_outbox o
        JOIN ldc_comms.notification_delivery d ON d.notification_delivery_id = (o.protected_payload::jsonb->>'delivery_id')::uuid
        JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
        WHERE o.intent_id = j.intent_id AND o.producer_module = 'communications'
          AND j.work_kind = 'reminder.synthetic.v1' AND j.state IN ('queued', 'retry')
          AND n.reminder_occurrence_id = ANY(p_occurrences)
        RETURNING j.intent_id, d.notification_delivery_id
    ), outbox AS (
        UPDATE ldc_ops.transactional_outbox o SET state = 'cancelled'
        FROM cancelled c WHERE c.intent_id = o.intent_id
    )
    UPDATE ldc_comms.notification_delivery d SET delivery_outcome = 'suppressed', outcome_time = clock_timestamp()
    FROM cancelled c WHERE c.notification_delivery_id = d.notification_delivery_id;

    RETURN v_count;
END;
$$;

CREATE FUNCTION ldc_comms_api.reminder_command(
    p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person uuid;
    v_now timestamptz := clock_timestamp();
    v_sched_id uuid;
    v_sched_event_id uuid;
    v_sched_start timestamptz;
    v_sched_effective_from timestamptz;
    v_offsets bigint[];
    v_offset bigint;
    v_rule_id uuid;
    v_reg record;
    v_occ_id uuid;
    v_template uuid;
    v_note_id uuid;
    v_channel text;
    v_delivery_id uuid;
    v_intent_id uuid;
    v_job_id uuid;
    v_due timestamptz;
    v_locale ldc_shared.language_code;
    v_rules jsonb := '[]'::jsonb;
    v_staged integer := 0;
    v_cancelled integer := 0;
    v_rule_ids uuid[];
    v_occurrences uuid[];
BEGIN
    IF p_correlation IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;
    v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.reminder.' || p_operation);
    v_person := (v_actor->>'person_id')::uuid;

    IF NOT ldc_comms_api.has_permission(v_actor, p_identity->>'aal', 'communications.publish', 'publish', 'announcement')
       AND NOT ldc_comms_api.has_permission(v_actor, p_identity->>'aal', 'communications.edit', 'edit', 'announcement') THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;

    SELECT coalesce(
        (SELECT e.event_id FROM ldc_event.event_schedule e WHERE e.event_schedule_id = (p_body->>'event_schedule_id')::uuid),
        (SELECT r.event_id FROM ldc_event.event_registration r WHERE r.event_registration_id = (p_body->>'event_registration_id')::uuid),
        (p_body->>'event_id')::uuid
    ) INTO v_sched_event_id;
    IF v_sched_event_id IS NULL OR (p_body ? 'event_id' AND v_sched_event_id <> (p_body->>'event_id')::uuid) THEN
        PERFORM ldc_comms_api.raise_err('not_found');
    END IF;
    PERFORM pg_advisory_xact_lock(52, hashtext(v_sched_event_id::text));
    v_now := clock_timestamp();

    IF p_operation = 'configure_rules' THEN
        SELECT event_schedule_id, event_id, start
        INTO v_sched_id, v_sched_event_id, v_sched_start
        FROM ldc_event.event_schedule
        WHERE event_schedule_id = (p_body->>'event_schedule_id')::uuid;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;

        IF p_body ? 'offsets_seconds' THEN
            SELECT array_agg(DISTINCT val::bigint ORDER BY val::bigint DESC) INTO v_offsets
            FROM jsonb_array_elements_text(p_body->'offsets_seconds') val;
        ELSE
            -- Default policy: 24 hours and 1 hour before local event start.
            v_offsets := ARRAY[86400::bigint, 3600::bigint];
        END IF;

        IF v_offsets IS NULL OR cardinality(v_offsets) = 0 OR EXISTS (SELECT 1 FROM unnest(v_offsets) o WHERE o < 0 OR o > 2592000) THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;

        FOREACH v_offset IN ARRAY v_offsets LOOP
            INSERT INTO ldc_comms.reminder_rule(reminder_rule_id, advance_interval, enabled, event_schedule_id)
            VALUES (gen_random_uuid(), v_offset, coalesce((p_body->>'enabled')::boolean, true), v_sched_id)
            ON CONFLICT (event_schedule_id, advance_interval)
            DO UPDATE SET enabled = excluded.enabled
            RETURNING reminder_rule_id INTO v_rule_id;
            v_rules := v_rules || jsonb_build_array(jsonb_build_object(
                'reminder_rule_id', v_rule_id, 'advance_interval', v_offset,
                'enabled', coalesce((p_body->>'enabled')::boolean, true)
            ));
        END LOOP;

        UPDATE ldc_comms.reminder_rule SET enabled = false
        WHERE event_schedule_id = v_sched_id AND advance_interval <> ALL(v_offsets);
        SELECT array_agg(ro.reminder_occurrence_id) INTO v_occurrences
        FROM ldc_comms.reminder_occurrence ro JOIN ldc_comms.reminder_rule rr USING (reminder_rule_id)
        WHERE rr.event_schedule_id = v_sched_id AND NOT rr.enabled AND ro.reminder_standing = 'scheduled';
        PERFORM ldc_comms_api.cancel_reminder_occurrences(v_occurrences, 'cancelled');

        PERFORM ldc_service.write_audit(v_person, 'comms.reminder.rules_configured', 'event_schedule',
            v_sched_id, p_correlation, 'rules_saved', 'communications.edit');
        RETURN jsonb_build_object('event_schedule_id', v_sched_id, 'rules', v_rules);

    ELSIF p_operation = 'stage_occurrences' THEN
        SELECT event_schedule_id, event_id, start, effective_from
        INTO v_sched_id, v_sched_event_id, v_sched_start, v_sched_effective_from
        FROM ldc_event.event_schedule
        WHERE event_schedule_id = (p_body->>'event_schedule_id')::uuid;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;

        IF EXISTS (SELECT 1 FROM ldc_event.event e WHERE e.event_id = v_sched_event_id AND e.cancelled_at IS NOT NULL) THEN
            RETURN jsonb_build_object('event_schedule_id', v_sched_id, 'staged', 0, 'reason', 'event_cancelled');
        END IF;

        SELECT array_agg(ro.reminder_occurrence_id) INTO v_occurrences
        FROM ldc_comms.reminder_occurrence ro JOIN ldc_comms.reminder_rule rr USING (reminder_rule_id)
        WHERE rr.event_schedule_id = v_sched_id AND ro.invalidated_at IS NULL
          AND (ro.schedule_start, ro.schedule_effective_from) IS DISTINCT FROM (v_sched_start, v_sched_effective_from);
        PERFORM ldc_comms_api.cancel_reminder_occurrences(v_occurrences, 'superseded');

        SELECT notification_template_edition_id INTO v_template
        FROM ldc_comms.notification_template_edition
        WHERE purpose = 'event.reminder.v1' AND effective_from <= v_now
        ORDER BY effective_from DESC LIMIT 1;
        IF v_template IS NULL THEN PERFORM ldc_comms_api.raise_err('template_unavailable'); END IF;

        FOR v_reg IN
            SELECT rr.reminder_rule_id, rr.advance_interval, er.event_registration_id, si.person_id
            FROM ldc_comms.reminder_rule rr
            JOIN ldc_event.event_registration er ON er.event_schedule_id = rr.event_schedule_id
            JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
            WHERE rr.event_schedule_id = v_sched_id
              AND rr.enabled IS TRUE
              AND er.registration_standing = 'confirmed'
              AND er.confirmed_at IS NOT NULL
              AND er.cancelled_at IS NULL
        LOOP
            v_due := v_sched_start - make_interval(secs => v_reg.advance_interval);
            -- Skip reminders whose due time has already passed.
            IF v_due <= v_now THEN CONTINUE; END IF;

            INSERT INTO ldc_comms.reminder_occurrence(
                reminder_occurrence_id, reminder_standing, reminder_rule_id, event_registration_id,
                schedule_start, schedule_effective_from, due_at
            ) VALUES (
                gen_random_uuid(), 'scheduled', v_reg.reminder_rule_id, v_reg.event_registration_id,
                v_sched_start, v_sched_effective_from, v_due
            )
            ON CONFLICT DO NOTHING
            RETURNING reminder_occurrence_id INTO v_occ_id;
            IF v_occ_id IS NULL THEN CONTINUE; END IF;

            SELECT coalesce(preferred_language_code, 'en'::ldc_shared.language_code) INTO v_locale
            FROM ldc_identity.person WHERE person_id = v_reg.person_id;

            v_note_id := gen_random_uuid();
            INSERT INTO ldc_comms.notification(
                notification_id, created_at, outcome_description, read, person_id,
                template_edition_id, reminder_occurrence_id, language_code, event_registration_id, outcome_occurrence
            ) VALUES (
                v_note_id, v_now, 'event.reminder', false, v_reg.person_id,
                v_template, v_occ_id, v_locale, v_reg.event_registration_id, 'reminder:' || v_occ_id::text
            );

            FOREACH v_channel IN ARRAY ARRAY['in_app', 'email'] LOOP
                v_delivery_id := gen_random_uuid();
                INSERT INTO ldc_comms.notification_delivery(notification_delivery_id, channel, delivery_outcome, notification_id)
                VALUES (v_delivery_id, v_channel, 'pending', v_note_id);
                v_intent_id := gen_random_uuid();
                v_job_id := gen_random_uuid();
                INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload)
                VALUES (
                    v_intent_id, 'communications', 'reminder.synthetic.v1', v_delivery_id::text, v_now, 'pending',
                    jsonb_build_object(
                        'version', 1, 'delivery_id', v_delivery_id,
                        'reminder_occurrence_id', v_occ_id, 'event_schedule_id', v_sched_id,
                        'due_at', v_due, 'channel', v_channel
                    )::text
                );
                INSERT INTO ldc_ops.background_job(job_id, intent_id, work_kind, eligible_at, state, attempt_limit)
                VALUES (v_job_id, v_intent_id, 'reminder.synthetic.v1', v_due, 'queued', 4);
            END LOOP;
            v_staged := v_staged + 1;
        END LOOP;

        PERFORM ldc_service.write_audit(v_person, 'comms.reminder.staged', 'event_schedule',
            v_sched_id, p_correlation, 'occurrences_staged', 'communications.edit');
        RETURN jsonb_build_object('event_schedule_id', v_sched_id, 'staged', v_staged);

    ELSIF p_operation = 'invalidate_schedule' THEN
        SELECT array_agg(reminder_rule_id) INTO v_rule_ids
        FROM ldc_comms.reminder_rule WHERE event_schedule_id = (p_body->>'event_schedule_id')::uuid;
        IF v_rule_ids IS NOT NULL THEN
            SELECT array_agg(reminder_occurrence_id) INTO v_occurrences FROM ldc_comms.reminder_occurrence
            WHERE reminder_rule_id = ANY(v_rule_ids);
            v_cancelled := ldc_comms_api.cancel_reminder_occurrences(v_occurrences, 'superseded');
        END IF;
        PERFORM ldc_service.write_audit(v_person, 'comms.reminder.schedule_invalidated', 'event_schedule',
            (p_body->>'event_schedule_id')::uuid, p_correlation, 'schedule_superseded', 'communications.publish');
        RETURN jsonb_build_object('invalidated', v_cancelled);

    ELSIF p_operation = 'invalidate_event' THEN
        SELECT array_agg(rr.reminder_rule_id) INTO v_rule_ids
        FROM ldc_comms.reminder_rule rr
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = rr.event_schedule_id
        WHERE es.event_id = (p_body->>'event_id')::uuid;
        IF v_rule_ids IS NOT NULL THEN
            UPDATE ldc_comms.reminder_rule SET enabled = false WHERE reminder_rule_id = ANY (v_rule_ids);
            SELECT array_agg(reminder_occurrence_id) INTO v_occurrences FROM ldc_comms.reminder_occurrence
            WHERE reminder_rule_id = ANY(v_rule_ids);
            v_cancelled := ldc_comms_api.cancel_reminder_occurrences(v_occurrences, 'cancelled');
        END IF;
        PERFORM ldc_service.write_audit(v_person, 'comms.reminder.event_invalidated', 'event',
            (p_body->>'event_id')::uuid, p_correlation, 'event_cancelled', 'communications.publish');
        RETURN jsonb_build_object('invalidated', v_cancelled);

    ELSIF p_operation = 'invalidate_registration' THEN
        SELECT array_agg(reminder_occurrence_id) INTO v_occurrences FROM ldc_comms.reminder_occurrence
        WHERE event_registration_id = (p_body->>'event_registration_id')::uuid;
        v_cancelled := ldc_comms_api.cancel_reminder_occurrences(v_occurrences, 'cancelled');

        PERFORM ldc_service.write_audit(v_person, 'comms.reminder.registration_invalidated', 'event_registration',
            (p_body->>'event_registration_id')::uuid, p_correlation, 'registration_changed', 'communications.publish');
        RETURN jsonb_build_object('invalidated', v_cancelled);
    END IF;

    PERFORM ldc_comms_api.raise_err('invalid_operation', '22023');
    RETURN NULL;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.reminder_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;
RESET ROLE;
