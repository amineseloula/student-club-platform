-- Package C owns receipts for A/E event consumption. The producers retain their outbox rows.
SET LOCAL search_path = pg_catalog;

GRANT USAGE ON SCHEMA ldc_finance TO ldc_comms_owner;
GRANT SELECT (refund_decision_id, refund_review_id) ON ldc_finance.refund_decision TO ldc_comms_owner;
CREATE POLICY comms_api_select ON ldc_finance.refund_decision FOR SELECT TO ldc_comms_owner USING (true);
CREATE POLICY comms_committed_event_read ON ldc_ops.transactional_outbox FOR SELECT TO ldc_comms_owner
USING (
    (producer_module = 'identity' AND event_kind IN (
        'student_verification.decided', 'membership.approved', 'membership.renewed', 'membership.rejected'
    )) OR (producer_module = 'finance' AND event_kind IN (
        'payment.verified', 'waiver.decided', 'refund_review.opened', 'refund.decided'
    ))
);

SET LOCAL ROLE ldc_comms_owner;

CREATE TABLE ldc_comms_api.producer_consumption (
    intent_id uuid PRIMARY KEY,
    processed_at timestamptz NOT NULL DEFAULT statement_timestamp(),
    notification_id uuid,
    retry_at timestamptz,
    outcome text NOT NULL CHECK (outcome IN ('staged', 'deferred', 'invalid_envelope', 'unavailable_source'))
);
REVOKE ALL ON ldc_comms_api.producer_consumption FROM PUBLIC;

CREATE FUNCTION ldc_comms_api.stage_channels(
    p_notice uuid, p_person uuid, p_channels jsonb, p_now timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_channel text;
    v_delivery uuid;
    v_intent uuid;
    v_job uuid;
    v_result jsonb := '[]'::jsonb;
BEGIN
    FOR v_channel IN SELECT DISTINCT value FROM jsonb_array_elements_text(p_channels) ORDER BY value LOOP
        IF v_channel NOT IN ('in_app', 'email') THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;
        INSERT INTO ldc_comms.notification_delivery(notification_delivery_id, channel, delivery_outcome, notification_id)
        VALUES (gen_random_uuid(), v_channel, 'pending', p_notice)
        ON CONFLICT (notification_id, channel) DO NOTHING
        RETURNING notification_delivery_id INTO v_delivery;
        IF v_delivery IS NULL THEN CONTINUE; END IF;

        v_intent := gen_random_uuid();
        v_job := gen_random_uuid();
        INSERT INTO ldc_ops.transactional_outbox(
            intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload
        ) VALUES (
            v_intent, 'communications', 'notification.comms.synthetic.v1', v_delivery::text, p_now, 'pending',
            jsonb_build_object('version', 1, 'delivery_id', v_delivery, 'person_id', p_person, 'channel', v_channel)::text
        );
        INSERT INTO ldc_ops.background_job(job_id, intent_id, work_kind, eligible_at, state, attempt_limit)
        VALUES (v_job, v_intent, 'notification.comms.synthetic.v1', p_now, 'queued', 4);
        v_result := v_result || jsonb_build_array(jsonb_build_object(
            'delivery_id', v_delivery, 'channel', v_channel, 'job_id', v_job
        ));
    END LOOP;
    RETURN v_result;
END;
$$;

CREATE FUNCTION ldc_comms_api.stage_announcement_notices(p_edition uuid, p_now timestamptz)
RETURNS void LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_template uuid;
    v_target record;
    v_notice uuid;
BEGIN
    SELECT notification_template_edition_id INTO v_template
    FROM ldc_comms.notification_template_edition
    WHERE purpose = 'site.announcement.v1' AND NOT essential AND effective_from <= p_now
    ORDER BY effective_from DESC LIMIT 1;
    IF v_template IS NULL THEN
        IF EXISTS (SELECT 1 FROM ldc_comms.recipient_snapshot WHERE announcement_edition_id = p_edition) THEN
            PERFORM ldc_comms_api.raise_err('template_unavailable');
        END IF;
        RETURN;
    END IF;
    FOR v_target IN
        SELECT s.recipient_snapshot_id, s.person_id, coalesce(p.preferred_language_code, 'en') AS language,
               preferences.channels
        FROM ldc_comms.recipient_snapshot s
        JOIN ldc_identity.person p ON p.person_id = s.person_id
        CROSS JOIN LATERAL (
            SELECT jsonb_agg(channel ORDER BY channel) AS channels
            FROM unnest(ARRAY['in_app', 'email']) chosen(channel)
            WHERE ldc_comms_api.preference_enabled(s.person_id, v_template, channel, p_now)
        ) preferences
        WHERE s.announcement_edition_id = p_edition AND preferences.channels IS NOT NULL
        ORDER BY s.person_id
    LOOP
        INSERT INTO ldc_comms.notification(
            notification_id, created_at, outcome_description, read, person_id,
            recipient_snapshot_id, template_edition_id, language_code, outcome_occurrence
        ) VALUES (
            gen_random_uuid(), p_now, 'announcement.published', false, v_target.person_id,
            v_target.recipient_snapshot_id, v_template, v_target.language, 'announcement:' || p_edition
        ) RETURNING notification_id INTO v_notice;
        PERFORM ldc_comms_api.stage_channels(v_notice, v_target.person_id, v_target.channels, p_now);
    END LOOP;
END;
$$;

CREATE FUNCTION ldc_comms_api.consume_producer_events()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_event record;
    v_envelope jsonb;
    v_notice jsonb;
    v_source text;
    v_count integer := 0;
BEGIN
    IF NOT ldc_comms_api.fixture_enabled('https://auth.fixture.invalid/auth/v1') THEN RETURN 0; END IF;
    FOR v_event IN
        SELECT o.intent_id, o.producer_module, o.event_kind, o.effect_ref, o.protected_payload
        FROM ldc_ops.transactional_outbox o
        WHERE ((o.producer_module = 'identity' AND o.event_kind IN (
            'student_verification.decided', 'membership.approved', 'membership.renewed', 'membership.rejected'
        )) OR (o.producer_module = 'finance' AND o.event_kind IN (
            'payment.verified', 'waiver.decided', 'refund_review.opened', 'refund.decided'
        ))) AND o.state IN ('pending', 'succeeded')
          AND NOT EXISTS (
              SELECT 1 FROM ldc_comms_api.producer_consumption c WHERE c.intent_id = o.intent_id
                AND (c.retry_at IS NULL OR c.retry_at > statement_timestamp())
          )
        ORDER BY o.occurred_at, o.intent_id
        LIMIT 32
    LOOP
        IF NOT pg_try_advisory_xact_lock(54, hashtext(v_event.intent_id::text)) THEN CONTINUE; END IF;
        INSERT INTO ldc_comms_api.producer_consumption AS c(intent_id, outcome)
        VALUES (v_event.intent_id, 'deferred')
        ON CONFLICT (intent_id) DO UPDATE SET processed_at = statement_timestamp()
        WHERE c.retry_at <= statement_timestamp();
        IF NOT FOUND THEN CONTINUE; END IF;
        BEGIN
            v_envelope := v_event.protected_payload::jsonb;
            IF NOT coalesce(v_envelope->>'version' = '1'
               AND v_envelope->>'producer' = v_event.producer_module
               AND v_envelope->>'kind' = v_event.event_kind
               AND v_envelope->>'effect_id' = v_event.effect_ref
               AND v_envelope->>'correlation_id' IS NOT NULL, false) THEN
                RAISE invalid_text_representation;
            END IF;
            v_source := CASE v_event.event_kind
                WHEN 'student_verification.decided' THEN 'verification_decision'
                WHEN 'payment.verified' THEN 'payment_verification'
                WHEN 'waiver.decided' THEN 'waiver_decision'
                WHEN 'refund_review.opened' THEN 'refund_review'
                WHEN 'refund.decided' THEN 'refund_decision'
                ELSE 'membership_decision'
            END;
            v_notice := ldc_comms_api.stage_notice(NULL, jsonb_build_object(
                'source_kind', v_source, 'source_id', v_event.effect_ref
            ), (v_envelope->>'correlation_id')::uuid);
            UPDATE ldc_comms_api.producer_consumption SET notification_id = (v_notice->>'notification_id')::uuid,
                outcome = 'staged', retry_at = NULL
            WHERE intent_id = v_event.intent_id;
            v_count := v_count + 1;
        EXCEPTION
            WHEN invalid_text_representation THEN
                UPDATE ldc_comms_api.producer_consumption SET outcome = 'invalid_envelope', retry_at = NULL
                WHERE intent_id = v_event.intent_id;
            WHEN raise_exception THEN
                IF SQLERRM NOT IN ('template_unavailable', 'not_found') THEN RAISE; END IF;
                UPDATE ldc_comms_api.producer_consumption
                SET outcome = CASE WHEN SQLERRM = 'not_found' THEN 'unavailable_source' ELSE 'deferred' END,
                    retry_at = CASE WHEN SQLERRM = 'template_unavailable' THEN statement_timestamp() + interval '1 minute' END
                WHERE intent_id = v_event.intent_id;
        END;
    END LOOP;
    RETURN v_count;
END;
$$;

-- Persist the boundary before crossing it. An expired attempt past this point
-- has unknown external outcome and must never be sent again automatically.
CREATE FUNCTION ldc_comms_api.begin_capture(p_job uuid, p_lease uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_delivery uuid;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    PERFORM 1 FROM ldc_ops.background_job WHERE job_id = p_job AND state = 'running'
      AND work_kind IN ('notification.comms.synthetic.v1', 'reminder.synthetic.v1', 'comms.reply.synthetic.v1')
    FOR UPDATE;
    IF NOT FOUND THEN RETURN false; END IF;
    SELECT (o.protected_payload::jsonb->>'delivery_id')::uuid INTO v_delivery
    FROM ldc_ops.background_job j JOIN ldc_ops.transactional_outbox o USING (intent_id)
    WHERE j.job_id = p_job;
    IF v_delivery IS NOT NULL AND NOT ldc_comms_api.eligible_delivery(v_delivery, clock_timestamp()) THEN
        RETURN false;
    END IF;
    UPDATE ldc_ops.job_attempt a SET outcome = 'capturing'
    FROM ldc_ops.worker_lease l
    WHERE l.lease_id = p_lease AND l.job_id = p_job AND l.worker_ref = session_user
      AND l.released_at IS NULL AND l.expires_at > clock_timestamp()
      AND a.job_id = p_job AND a.attempt_number = l.lease_generation
      AND a.finished_at IS NULL AND a.outcome = 'running';
    RETURN FOUND;
END;
$$;

CREATE FUNCTION ldc_comms_api.recover_interrupted_dispatch(p_job uuid, p_now timestamptz)
RETURNS boolean LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_payload jsonb;
    v_intent uuid;
BEGIN
    UPDATE ldc_ops.job_attempt SET outcome = 'uncertain', finished_at = p_now, redacted_error = 'capture_interrupted'
    WHERE job_id = p_job AND outcome = 'capturing' AND finished_at IS NULL;
    IF NOT FOUND THEN RETURN false; END IF;
    UPDATE ldc_ops.worker_lease SET released_at = p_now WHERE job_id = p_job AND released_at IS NULL;
    UPDATE ldc_ops.background_job SET state = 'uncertain' WHERE job_id = p_job RETURNING intent_id INTO v_intent;
    UPDATE ldc_ops.transactional_outbox SET state = 'uncertain' WHERE intent_id = v_intent
    RETURNING protected_payload::jsonb INTO v_payload;
    UPDATE ldc_comms.notification_delivery SET delivery_outcome = 'uncertain', outcome_time = p_now
    WHERE notification_delivery_id = (v_payload->>'delivery_id')::uuid;
    PERFORM ldc_comms_api.refresh_reminder_outcome((v_payload->>'delivery_id')::uuid);
    UPDATE ldc_comms.correspondence_attempt SET outcome = 'uncertain'
    WHERE correspondence_attempt_id = (v_payload->>'attempt_id')::uuid;
    UPDATE ldc_comms.correspondence_item SET delivery_finding = 'uncertain'
    WHERE correspondence_item_id = (v_payload->>'item_id')::uuid;
    RETURN true;
END;
$$;

CREATE FUNCTION ldc_comms_api.refresh_reminder_outcome(p_delivery uuid)
RETURNS void LANGUAGE sql SET search_path = pg_catalog AS $$
    UPDATE ldc_comms.reminder_occurrence ro
    SET reminder_standing = CASE
        WHEN outcomes.delivered THEN 'delivered'
        WHEN outcomes.uncertain THEN 'uncertain'
        ELSE 'suppressed'
    END
    FROM (
        SELECT n.reminder_occurrence_id, bool_or(d.delivery_outcome = 'delivered') AS delivered,
               bool_or(d.delivery_outcome = 'uncertain') AS uncertain,
               bool_or(d.delivery_outcome = 'pending') AS pending
        FROM ldc_comms.notification_delivery origin
        JOIN ldc_comms.notification n USING (notification_id)
        JOIN ldc_comms.notification_delivery d USING (notification_id)
        WHERE origin.notification_delivery_id = p_delivery AND n.reminder_occurrence_id IS NOT NULL
        GROUP BY n.reminder_occurrence_id
    ) outcomes
    WHERE ro.reminder_occurrence_id = outcomes.reminder_occurrence_id
      AND ro.reminder_standing IN ('scheduled', 'uncertain', 'delivered')
      AND ro.invalidated_at IS NULL
      AND (outcomes.delivered OR outcomes.uncertain OR NOT outcomes.pending)
$$;

REVOKE ALL ON FUNCTION ldc_comms_api.stage_notice(jsonb, jsonb, uuid),
    ldc_comms_api.stage_channels(uuid, uuid, jsonb, timestamptz),
    ldc_comms_api.stage_announcement_notices(uuid, timestamptz),
    ldc_comms_api.recover_interrupted_dispatch(uuid, timestamptz), ldc_comms_api.refresh_reminder_outcome(uuid),
    ldc_comms_api.consume_producer_events(), ldc_comms_api.begin_capture(uuid, uuid)
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_comms_api.consume_producer_events(), ldc_comms_api.begin_capture(uuid, uuid)
TO ldc_worker_runtime;
RESET ROLE;
