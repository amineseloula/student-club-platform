-- Work Package C (053): Public contact inquiry (FR-COM-008) and
-- shared staff inbox / ordered correspondence / independent read progress /
-- synthetic reply attempts & manual correlation review (FR-COM-009, D033, Q24/Q44 gated).
SET LOCAL search_path = pg_catalog;

GRANT SELECT, INSERT, UPDATE ON
    ldc_comms.contact_conversation,
    ldc_comms.correspondence_item,
    ldc_comms.staff_read_progress,
    ldc_comms.correspondence_attempt
TO ldc_comms_owner;
GRANT INSERT ON ldc_shared.audit_event, ldc_shared.historical_actor TO ldc_comms_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_comms.contact_conversation',
        'ldc_comms.correspondence_item',
        'ldc_comms.staff_read_progress',
        'ldc_comms.correspondence_attempt'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_insert ON %s FOR INSERT TO ldc_comms_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_update ON %s FOR UPDATE TO ldc_comms_owner USING (true) WITH CHECK (true)', tab);
    END LOOP;
END;
$policies$;

CREATE POLICY comms_audit_insert ON ldc_shared.audit_event FOR INSERT TO ldc_comms_owner WITH CHECK (true);
CREATE POLICY comms_hist_insert ON ldc_shared.historical_actor FOR INSERT TO ldc_comms_owner WITH CHECK (true);

-- Preserve the exact historical code before introducing the v1 workflow stages.
ALTER TABLE ldc_comms.contact_conversation ADD COLUMN legacy_handling_stage text;
UPDATE ldc_comms.contact_conversation
SET legacy_handling_stage = handling_stage, handling_stage = 'open'
WHERE handling_stage NOT IN ('open', 'in_progress', 'awaiting_reply', 'resolved', 'closed');
ALTER TABLE ldc_comms.contact_conversation
    ADD CONSTRAINT ck_c13_stage CHECK (handling_stage IN ('open', 'in_progress', 'awaiting_reply', 'resolved', 'closed'));
-- Retain all prior evidence verbatim, including labels outside the new vocabulary.
ALTER TABLE ldc_comms.correspondence_attempt
    ADD COLUMN legacy_outcome text, ADD COLUMN legacy_direction text;
UPDATE ldc_comms.correspondence_attempt SET legacy_outcome = outcome, legacy_direction = direction;
UPDATE ldc_comms.correspondence_attempt SET outcome = 'uncertain'
WHERE outcome NOT IN ('queued','delivered','transient','failed','uncertain','matched',
                      'pending_manual_review','resolved_manual','dismissed');
ALTER TABLE ldc_comms.correspondence_item
    ADD CONSTRAINT ck_c14_direction CHECK (direction IN ('inbound', 'outbound'));
ALTER TABLE ldc_comms.correspondence_attempt
    ADD CONSTRAINT ck_c16_direction CHECK (legacy_direction IS NOT NULL OR direction IN ('inbound', 'outbound'));
ALTER TABLE ldc_comms.correspondence_attempt
    ADD COLUMN job_id uuid REFERENCES ldc_ops.background_job(job_id),
    ADD COLUMN inbound_message text,
    ADD COLUMN inbound_reply_ref text,
    ADD COLUMN inbound_conversation_ref uuid,
    ADD COLUMN inbound_sender text,
    ADD COLUMN resolved_at timestamptz,
    ADD COLUMN resolver_actor_id uuid REFERENCES ldc_shared.historical_actor(historical_actor_id),
    ADD COLUMN resolution_note text,
    ADD CONSTRAINT ck_c16_outcome CHECK (outcome IN (
        'queued', 'delivered', 'transient', 'failed', 'uncertain',
        'matched', 'pending_manual_review', 'resolved_manual', 'dismissed'
    ));

-- Unique external provider reference when present prevents duplicate inbound replay.
CREATE UNIQUE INDEX uk_comms_attempt_provider_ref
    ON ldc_comms.correspondence_attempt (provider_namespace, external_message_ref)
    WHERE direction = 'inbound' AND legacy_outcome IS NULL
      AND provider_namespace IS NOT NULL AND external_message_ref IS NOT NULL;

SET LOCAL ROLE ldc_comms_owner;

-- Anonymous public inquiry intake (FR-COM-008): NO staff content returned, strict consent & idempotency.
CREATE FUNCTION ldc_comms_api.submit_contact_inquiry(p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_now timestamptz := clock_timestamp();
    v_name text := btrim(coalesce(p_body->>'name', ''));
    v_email text := lower(btrim(coalesce(p_body->>'reply_address', '')));
    v_subject text := btrim(coalesce(p_body->>'subject', ''));
    v_message text := btrim(coalesce(p_body->>'message', ''));
    v_consent boolean := coalesce((p_body->>'consent')::boolean, false);
    v_key text := p_body->>'idempotency_key';
    v_scope text := 'comms.contact_inquiry.v1';
    v_requester text;
    v_fingerprint text;
    v_existing ldc_ops.idempotency_record%ROWTYPE;
    v_conv_id uuid;
    v_item_id uuid;
    v_hist uuid;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    IF p_correlation IS NULL OR v_key IS NULL OR v_key = '' THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;
    IF length(v_name) NOT BETWEEN 1 AND 120
       OR length(v_subject) NOT BETWEEN 1 AND 200
       OR length(v_message) NOT BETWEEN 1 AND 4000
       OR v_email !~ '^[^@\s]{1,64}@[^@\s]{1,190}\.[^@\s]{2,24}$'
       OR NOT v_consent THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;

    -- Store hashed requester scope in idempotency_record (no raw email PII).
    v_requester := encode(sha256(convert_to(v_email, 'UTF8')), 'hex');
    v_fingerprint := encode(sha256(convert_to(jsonb_build_object(
        'name', v_name, 'reply_address', v_email, 'subject', v_subject, 'message', v_message, 'consent', v_consent
    )::text, 'UTF8')), 'hex');

    INSERT INTO ldc_ops.idempotency_record(record_id, operation_scope, requester_scope, request_key, input_fingerprint, expires_at)
    VALUES (gen_random_uuid(), v_scope, v_requester, v_key, v_fingerprint, v_now + interval '1 day')
    ON CONFLICT (operation_scope, requester_scope, request_key) DO NOTHING;

    SELECT * INTO STRICT v_existing FROM ldc_ops.idempotency_record
    WHERE operation_scope = v_scope AND requester_scope = v_requester AND request_key = v_key FOR UPDATE;
    IF v_existing.input_fingerprint <> v_fingerprint OR v_existing.expires_at <= v_now THEN
        PERFORM ldc_comms_api.raise_err('conflict', '23505');
    END IF;
    IF v_existing.outcome_ref IS NOT NULL THEN
        RETURN jsonb_build_object('reference', v_existing.outcome_ref::uuid, 'status', 'received', 'replayed', true);
    END IF;

    v_conv_id := gen_random_uuid();
    v_item_id := gen_random_uuid();
    INSERT INTO ldc_comms.contact_conversation(
        contact_conversation_id, opened_at, subject, contact_name, reply_address, handling_stage, consent_indication
    ) VALUES (v_conv_id, v_now, v_subject, v_name, v_email, 'open', true);

    INSERT INTO ldc_comms.correspondence_item(
        correspondence_item_id, direction, message, recorded_at, external_correspondent, message_order, conversation_id
    ) VALUES (v_item_id, 'inbound', v_message, v_now, v_email, 1, v_conv_id);

    -- Anonymous audit attribution (no personal account or message body recorded).
    v_hist := gen_random_uuid();
    INSERT INTO ldc_shared.historical_actor(historical_actor_id, actor_kind, authority_description)
    VALUES (v_hist, 'anonymous', 'public_contact_inquiry');
    INSERT INTO ldc_shared.audit_event(audit_event_id, occurred_at, action, result, reason,
        subject_description, authority_exercised, historical_actor_id)
    VALUES (gen_random_uuid(), v_now, 'comms.contact.inquiry_submitted', 'committed', 'public_intake',
        jsonb_build_object('version', 1, 'type', 'contact_conversation', 'id', v_conv_id, 'correlation', p_correlation)::text,
        'public_rate_limited', v_hist);

    UPDATE ldc_ops.idempotency_record SET outcome_ref = v_conv_id::text WHERE record_id = v_existing.record_id;
    RETURN jsonb_build_object('reference', v_conv_id, 'status', 'received', 'replayed', false);
END;
$$;

-- Staff contact inbox & correspondence command router (FR-COM-009, D033).
CREATE FUNCTION ldc_comms_api.contact_command(
    p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person uuid;
    v_aal text := p_identity->>'aal';
    v_now timestamptz := clock_timestamp();
    v_conv_id uuid;
    v_conv ldc_comms.contact_conversation%ROWTYPE;
    v_item_id uuid;
    v_item ldc_comms.correspondence_item%ROWTYPE;
    v_attempt_id uuid;
    v_attempt ldc_comms.correspondence_attempt%ROWTYPE;
    v_next_order bigint;
    v_hist uuid;
    v_limit integer;
    v_before timestamptz;
    v_before_id uuid;
    v_stage text;
    v_expected_stage text;
    v_intent_id uuid;
    v_job_id uuid;
    v_namespace text;
    v_ext_ref text;
    v_evidence text;
    v_target_conv uuid;
    v_key uuid;
    v_replayed uuid;
BEGIN
    IF p_correlation IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;
    IF p_operation IN ('list', 'get', 'list_manual_reviews') THEN
        v_actor := ldc_comms_api.require_actor_read(p_identity);
    ELSE
        v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.contact.' || p_operation);
    END IF;
    v_person := (v_actor->>'person_id')::uuid;

    -- Read-scoped operations require inbox.read (+ AAL2 if privileged).
    IF p_operation IN ('list', 'get', 'mark_read', 'list_manual_reviews') THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'inbox.read', 'read', 'contact_conversation') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    END IF;

    -- Mutating correspondence operations require inbox.reply (+ AAL2 if privileged).
    IF p_operation IN ('update_status', 'reply', 'record_inbound', 'resolve_manual_match') THEN
        IF NOT ldc_comms_api.has_permission(v_actor, v_aal, 'inbox.reply', 'reply', 'contact_conversation') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    END IF;

    IF p_operation = 'list' THEN
        v_limit := least(100, greatest(1, coalesce((p_body->>'limit')::integer, 20)));
        v_before := (p_body->>'before')::timestamptz;
        v_before_id := (p_body->>'before_id')::uuid;
        IF (v_before IS NULL) <> (v_before_id IS NULL) THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;
        RETURN coalesce((
            SELECT jsonb_agg(to_jsonb(r) ORDER BY r.opened_at DESC, r.conversation_id DESC)
            FROM (
                SELECT
                    c.contact_conversation_id AS conversation_id,
                    c.opened_at,
                    c.subject,
                    c.contact_name,
                    c.handling_stage,
                    c.consent_indication,
                    (SELECT max(i.message_order) FROM ldc_comms.correspondence_item i WHERE i.conversation_id = c.contact_conversation_id) AS latest_message_order,
                    (SELECT i.message_order FROM ldc_comms.staff_read_progress srp
                     JOIN ldc_comms.correspondence_item i ON i.correspondence_item_id = srp.last_read_item_id
                     WHERE srp.conversation_id = c.contact_conversation_id AND srp.reader_person_id = v_person) AS my_last_read_order,
                    (SELECT srp.last_read_item_id FROM ldc_comms.staff_read_progress srp
                     WHERE srp.conversation_id = c.contact_conversation_id AND srp.reader_person_id = v_person) AS my_last_read_item_id,
                    (SELECT count(*) FROM ldc_comms.correspondence_item i
                     WHERE i.conversation_id = c.contact_conversation_id
                       AND i.message_order > coalesce((
                           SELECT li.message_order FROM ldc_comms.staff_read_progress srp
                           JOIN ldc_comms.correspondence_item li ON li.correspondence_item_id = srp.last_read_item_id
                           WHERE srp.conversation_id = c.contact_conversation_id AND srp.reader_person_id = v_person
                       ), 0)) AS my_unread_count
                FROM ldc_comms.contact_conversation c
                WHERE (p_body->>'stage' IS NULL OR c.handling_stage = p_body->>'stage')
                  AND (v_before IS NULL OR (c.opened_at, c.contact_conversation_id) < (v_before, v_before_id))
                ORDER BY c.opened_at DESC, c.contact_conversation_id DESC
                LIMIT v_limit + 1
            ) r
        ), '[]'::jsonb);

    ELSIF p_operation = 'get' THEN
        v_conv_id := (p_body->>'conversation_id')::uuid;
        SELECT * INTO v_conv FROM ldc_comms.contact_conversation WHERE contact_conversation_id = v_conv_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        RETURN jsonb_build_object(
            'conversation_id', v_conv.contact_conversation_id,
            'opened_at', v_conv.opened_at,
            'subject', v_conv.subject,
            'contact_name', v_conv.contact_name,
            'reply_address', v_conv.reply_address,
            'handling_stage', v_conv.handling_stage,
            'consent_indication', v_conv.consent_indication,
            'my_read_progress', (
                SELECT jsonb_build_object('last_read_item_id', srp.last_read_item_id, 'updated_at', srp.updated_at)
                FROM ldc_comms.staff_read_progress srp
                WHERE srp.conversation_id = v_conv_id AND srp.reader_person_id = v_person
            ),
            'items', coalesce((
                SELECT jsonb_agg(jsonb_build_object(
                    'item_id', i.correspondence_item_id,
                    'direction', i.direction,
                    'message', i.message,
                    'recorded_at', i.recorded_at,
                    'delivery_finding', i.delivery_finding,
                    'message_order', i.message_order,
                    'handler_actor_id', i.handler_actor_id,
                    'attempts', coalesce((
                        SELECT jsonb_agg(jsonb_build_object(
                            'attempt_id', a.correspondence_attempt_id,
                            'attempt_time', a.attempt_time,
                            'direction', a.direction,
                            'outcome', a.outcome,
                            'provider_namespace', a.provider_namespace,
                            'external_message_ref', a.external_message_ref,
                            'resolved_at', a.resolved_at,
                            'resolution_note', a.resolution_note,
                            'transport_attempts', coalesce((
                                SELECT jsonb_agg(jsonb_build_object(
                                    'number', ja.attempt_number, 'started_at', ja.started_at,
                                    'finished_at', ja.finished_at, 'outcome', ja.outcome
                                ) ORDER BY ja.attempt_number)
                                FROM ldc_ops.job_attempt ja WHERE ja.job_id = a.job_id
                            ), '[]'::jsonb)
                        ) ORDER BY a.attempt_time, a.correspondence_attempt_id)
                        FROM ldc_comms.correspondence_attempt a WHERE a.correspondence_item_id = i.correspondence_item_id
                    ), '[]'::jsonb)
                ) ORDER BY i.message_order)
                FROM ldc_comms.correspondence_item i WHERE i.conversation_id = v_conv_id
            ), '[]'::jsonb)
        );

    ELSIF p_operation = 'mark_read' THEN
        v_conv_id := (p_body->>'conversation_id')::uuid;
        v_item_id := (p_body->>'last_read_item_id')::uuid;
        -- LC-RC39: Strictly reject a pointer belonging to a different conversation.
        SELECT * INTO v_item FROM ldc_comms.correspondence_item WHERE correspondence_item_id = v_item_id;
        IF NOT FOUND OR v_item.conversation_id <> v_conv_id THEN
            PERFORM ldc_comms_api.raise_err('cross_thread_item');
        END IF;
        INSERT INTO ldc_comms.staff_read_progress(
            staff_read_progress_id, updated_at, conversation_id, reader_person_id, last_read_item_id
        ) VALUES (gen_random_uuid(), v_now, v_conv_id, v_person, v_item_id)
        ON CONFLICT (conversation_id, reader_person_id)
        DO UPDATE SET last_read_item_id = excluded.last_read_item_id, updated_at = excluded.updated_at;
        RETURN jsonb_build_object('conversation_id', v_conv_id, 'last_read_item_id', v_item_id, 'updated_at', v_now);

    ELSIF p_operation = 'update_status' THEN
        v_conv_id := (p_body->>'conversation_id')::uuid;
        v_stage := p_body->>'handling_stage';
        v_expected_stage := p_body->>'expected_stage';
        IF v_stage NOT IN ('open', 'in_progress', 'awaiting_reply', 'resolved', 'closed') THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;
        SELECT * INTO v_conv FROM ldc_comms.contact_conversation WHERE contact_conversation_id = v_conv_id FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        IF v_expected_stage IS NOT NULL AND v_conv.handling_stage <> v_expected_stage THEN
            PERFORM ldc_comms_api.raise_err('conflict');
        END IF;
        UPDATE ldc_comms.contact_conversation SET handling_stage = v_stage WHERE contact_conversation_id = v_conv_id;
        PERFORM ldc_service.write_audit(v_person, 'comms.contact.status_updated', 'contact_conversation',
            v_conv_id, p_correlation, v_stage, 'inbox.reply');
        RETURN jsonb_build_object('conversation_id', v_conv_id, 'handling_stage', v_stage);

    ELSIF p_operation = 'reply' THEN
        v_key := (p_body->>'idempotency_key')::uuid;
        v_replayed := ldc_service.completed_identity_request('comms.contact.reply.v1', v_person, v_key, p_body);
        IF v_replayed IS NOT NULL THEN
            RETURN jsonb_build_object('item_id', v_replayed, 'status', 'queued', 'replayed', true);
        END IF;

        v_conv_id := (p_body->>'conversation_id')::uuid;
        SELECT * INTO v_conv FROM ldc_comms.contact_conversation WHERE contact_conversation_id = v_conv_id FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        IF p_body ? 'expected_stage' AND v_conv.handling_stage <> (p_body->>'expected_stage') THEN
            PERFORM ldc_comms_api.raise_err('conflict');
        END IF;

        SELECT coalesce(max(message_order), 0) + 1 INTO v_next_order
        FROM ldc_comms.correspondence_item WHERE conversation_id = v_conv_id;

        v_hist := ldc_comms_api.resolve_historical_actor(
            v_person, 'comms.contact.reply_queued', 'contact_conversation',
            v_conv_id, p_correlation, 'reply_queued', 'inbox.reply'
        );
        v_item_id := gen_random_uuid();
        v_attempt_id := gen_random_uuid();
        INSERT INTO ldc_comms.correspondence_item(
            correspondence_item_id, direction, message, recorded_at, delivery_finding,
            message_order, conversation_id, handler_actor_id
        ) VALUES (
            v_item_id, 'outbound', btrim(p_body->>'message'), v_now, 'queued',
            v_next_order, v_conv_id, v_hist
        );
        INSERT INTO ldc_comms.correspondence_attempt(
            correspondence_attempt_id, attempt_time, direction, correlation_evidence, outcome,
            correspondence_item_id, staff_actor_id, provider_namespace, external_message_ref
        ) VALUES (
            v_attempt_id, v_now, 'outbound', 'synthetic:' || v_conv_id::text, 'queued',
            v_item_id, v_hist, 'synthetic.capture.invalid', v_attempt_id::text
        );
        UPDATE ldc_comms.contact_conversation SET handling_stage = 'awaiting_reply'
        WHERE contact_conversation_id = v_conv_id AND handling_stage IN ('open', 'in_progress');

        v_intent_id := gen_random_uuid();
        v_job_id := gen_random_uuid();
        INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload)
        VALUES (
            v_intent_id, 'communications', 'comms.reply.synthetic.v1', v_attempt_id::text, v_now, 'pending',
            jsonb_build_object('version', 1, 'attempt_id', v_attempt_id, 'item_id', v_item_id, 'conversation_id', v_conv_id)::text
        );
        INSERT INTO ldc_ops.background_job(job_id, intent_id, work_kind, eligible_at, state, attempt_limit)
        VALUES (v_job_id, v_intent_id, 'comms.reply.synthetic.v1', v_now, 'queued', 4);
        UPDATE ldc_comms.correspondence_attempt SET job_id = v_job_id
        WHERE correspondence_attempt_id = v_attempt_id;

        PERFORM ldc_service.complete_identity_request('comms.contact.reply.v1', v_person, v_key, p_body, v_item_id);
        RETURN jsonb_build_object(
            'conversation_id', v_conv_id, 'item_id', v_item_id, 'attempt_id', v_attempt_id,
            'job_id', v_job_id, 'message_order', v_next_order, 'status', 'queued', 'replayed', false
        );

    ELSIF p_operation = 'record_inbound' THEN
        -- Synthetic inbound correlation check (D033, Q24/Q44): NEVER match on subject alone!
        v_namespace := btrim(coalesce(p_body->>'provider_namespace', ''));
        v_ext_ref := btrim(coalesce(p_body->>'external_message_ref', ''));
        v_evidence := btrim(coalesce(p_body->>'correlation_evidence', ''));
        IF v_namespace = '' OR v_ext_ref = '' THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;
        PERFORM pg_advisory_xact_lock(53, hashtext(v_namespace || ':' || v_ext_ref));

        -- Duplicate external message ref is safely rejected/deduplicated.
        IF EXISTS (
            SELECT 1 FROM ldc_comms.correspondence_attempt
            WHERE direction = 'inbound' AND provider_namespace = v_namespace AND external_message_ref = v_ext_ref
        ) THEN
            SELECT * INTO v_attempt FROM ldc_comms.correspondence_attempt
            WHERE direction = 'inbound' AND provider_namespace = v_namespace AND external_message_ref = v_ext_ref
            ORDER BY attempt_time, correspondence_attempt_id LIMIT 1;
            RETURN jsonb_build_object(
                'attempt_id', v_attempt.correspondence_attempt_id,
                'outcome', v_attempt.outcome,
                'item_id', v_attempt.correspondence_item_id,
                'replayed', true
            );
        END IF;

        v_hist := ldc_comms_api.resolve_historical_actor(
            v_person, 'comms.contact.inbound_recorded', 'contact_conversation',
            coalesce((p_body->>'conversation_id')::uuid, v_person), p_correlation, 'inbound_correlation', 'inbox.reply'
        );

        -- Match ONLY via trusted provider reply reference (in_reply_to_attempt_ref), never by subject.
        IF v_namespace = 'synthetic.capture.invalid'
           AND nullif(btrim(p_body->>'in_reply_to_ref'), '') IS NOT NULL THEN
            SELECT count(DISTINCT ci.conversation_id), min(ci.conversation_id::text)::uuid
            INTO v_next_order, v_target_conv
            FROM ldc_comms.correspondence_attempt pa
            JOIN ldc_comms.correspondence_item ci ON ci.correspondence_item_id = pa.correspondence_item_id
            WHERE pa.provider_namespace = v_namespace
              AND pa.external_message_ref = btrim(p_body->>'in_reply_to_ref')
              AND pa.direction = 'outbound' AND pa.outcome = 'delivered';
            IF v_next_order <> 1 OR (p_body ? 'conversation_id'
                AND v_target_conv IS DISTINCT FROM (p_body->>'conversation_id')::uuid) THEN
                v_target_conv := NULL;
            END IF;
        END IF;

        -- Route ambiguous or missing correlation evidence to authorized manual review (LC-RC40).
        IF v_target_conv IS NULL THEN
            v_attempt_id := gen_random_uuid();
            INSERT INTO ldc_comms.correspondence_attempt(
                correspondence_attempt_id, attempt_time, direction, correlation_evidence, outcome,
                correspondence_item_id, staff_actor_id, provider_namespace, external_message_ref,
                inbound_message, inbound_reply_ref, inbound_conversation_ref, inbound_sender
            ) VALUES (
                v_attempt_id, v_now, 'inbound',
                coalesce(nullif(v_evidence, ''), 'unmatched_or_ambiguous'), 'pending_manual_review',
                NULL, v_hist, v_namespace, v_ext_ref,
                p_body->>'message', p_body->>'in_reply_to_ref',
                (p_body->>'conversation_id')::uuid, p_body->>'external_correspondent'
            );
            RETURN jsonb_build_object(
                'attempt_id', v_attempt_id, 'outcome', 'pending_manual_review',
                'conversation_id', NULL, 'item_id', NULL, 'replayed', false
            );
        END IF;

        SELECT * INTO v_conv FROM ldc_comms.contact_conversation WHERE contact_conversation_id = v_target_conv FOR UPDATE;
        SELECT coalesce(max(message_order), 0) + 1 INTO v_next_order
        FROM ldc_comms.correspondence_item WHERE conversation_id = v_target_conv;
        v_item_id := gen_random_uuid();
        v_attempt_id := gen_random_uuid();
        INSERT INTO ldc_comms.correspondence_item(
            correspondence_item_id, direction, message, recorded_at, delivery_finding,
            external_correspondent, message_order, conversation_id, handler_actor_id
        ) VALUES (
            v_item_id, 'inbound', p_body->>'message', v_now, 'received',
            btrim(coalesce(p_body->>'external_correspondent', v_conv.reply_address)),
            v_next_order, v_target_conv, v_hist
        );
        INSERT INTO ldc_comms.correspondence_attempt(
            correspondence_attempt_id, attempt_time, direction, correlation_evidence, outcome,
            correspondence_item_id, staff_actor_id, provider_namespace, external_message_ref,
            inbound_message, inbound_reply_ref, inbound_conversation_ref, inbound_sender
        ) VALUES (
            v_attempt_id, v_now, 'inbound', v_evidence, 'matched',
            v_item_id, v_hist, v_namespace, v_ext_ref,
            p_body->>'message', p_body->>'in_reply_to_ref',
            (p_body->>'conversation_id')::uuid, p_body->>'external_correspondent'
        );
        UPDATE ldc_comms.contact_conversation SET handling_stage = 'in_progress'
        WHERE contact_conversation_id = v_target_conv AND handling_stage IN ('awaiting_reply', 'open');
        RETURN jsonb_build_object(
            'attempt_id', v_attempt_id, 'outcome', 'matched',
            'conversation_id', v_target_conv, 'item_id', v_item_id, 'message_order', v_next_order, 'replayed', false
        );

    ELSIF p_operation = 'list_manual_reviews' THEN
        RETURN coalesce((
            SELECT jsonb_agg(jsonb_build_object(
                'attempt_id', a.correspondence_attempt_id,
                'attempt_time', a.attempt_time,
                'provider_namespace', a.provider_namespace,
                'external_message_ref', a.external_message_ref,
                'correlation_evidence', a.correlation_evidence,
                'message', a.inbound_message,
                'in_reply_to_ref', a.inbound_reply_ref,
                'conversation_id', a.inbound_conversation_ref,
                'outcome', a.outcome
            ) ORDER BY a.attempt_time DESC, a.correspondence_attempt_id DESC)
            FROM ldc_comms.correspondence_attempt a
            WHERE a.outcome = 'pending_manual_review'
        ), '[]'::jsonb);

    ELSIF p_operation = 'resolve_manual_match' THEN
        v_attempt_id := (p_body->>'attempt_id')::uuid;
        SELECT * INTO v_attempt FROM ldc_comms.correspondence_attempt
        WHERE correspondence_attempt_id = v_attempt_id FOR UPDATE;
        IF NOT FOUND OR v_attempt.outcome <> 'pending_manual_review' THEN
            PERFORM ldc_comms_api.raise_err('conflict');
        END IF;
        v_hist := ldc_comms_api.resolve_historical_actor(
            v_person, 'comms.contact.manual_match_resolved', 'correspondence_attempt',
            v_attempt_id, p_correlation, coalesce(p_body->>'resolution', 'attach'), 'inbox.reply'
        );
        IF coalesce(p_body->>'resolution', 'attach') = 'dismiss' THEN
            UPDATE ldc_comms.correspondence_attempt
            SET outcome = 'dismissed', resolver_actor_id = v_hist, resolved_at = v_now,
                resolution_note = p_body->>'message'
            WHERE correspondence_attempt_id = v_attempt_id;
            RETURN jsonb_build_object('attempt_id', v_attempt_id, 'outcome', 'dismissed');
        END IF;

        v_target_conv := (p_body->>'conversation_id')::uuid;
        IF coalesce(v_attempt.inbound_message, nullif(btrim(p_body->>'message'), '')) IS NULL THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;
        SELECT * INTO v_conv FROM ldc_comms.contact_conversation WHERE contact_conversation_id = v_target_conv FOR UPDATE;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        SELECT coalesce(max(message_order), 0) + 1 INTO v_next_order
        FROM ldc_comms.correspondence_item WHERE conversation_id = v_target_conv;
        v_item_id := gen_random_uuid();
        INSERT INTO ldc_comms.correspondence_item(
            correspondence_item_id, direction, message, recorded_at, delivery_finding,
            external_correspondent, message_order, conversation_id, handler_actor_id
        ) VALUES (
            v_item_id, 'inbound', coalesce(v_attempt.inbound_message, btrim(p_body->>'message')),
            v_attempt.attempt_time, 'received_manual',
            coalesce(v_attempt.inbound_sender, v_conv.reply_address), v_next_order, v_target_conv, v_hist
        );
        UPDATE ldc_comms.correspondence_attempt
        SET outcome = 'resolved_manual', correspondence_item_id = v_item_id,
            resolver_actor_id = v_hist, resolved_at = v_now, resolution_note = p_body->>'message'
        WHERE correspondence_attempt_id = v_attempt_id;
        RETURN jsonb_build_object(
            'attempt_id', v_attempt_id, 'outcome', 'resolved_manual',
            'conversation_id', v_target_conv, 'item_id', v_item_id, 'message_order', v_next_order
        );
    END IF;

    PERFORM ldc_comms_api.raise_err('invalid_operation', '22023');
    RETURN NULL;
END;
$$;

-- Worker: prepare and finish synthetic outbound contact reply attempts.
CREATE FUNCTION ldc_comms_api.prepare_reply_attempt(p_job uuid, p_lease uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_now timestamptz := clock_timestamp();
    v_detail jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    SELECT jsonb_build_object(
        'attempt_id', a.correspondence_attempt_id,
        'item_id', a.correspondence_item_id,
        'conversation_id', i.conversation_id,
        'message', i.message
    ) INTO v_detail
    FROM ldc_ops.background_job j
    JOIN ldc_ops.worker_lease l ON l.job_id = j.job_id
    JOIN ldc_ops.transactional_outbox o ON o.intent_id = j.intent_id
    JOIN ldc_comms.correspondence_attempt a ON a.correspondence_attempt_id = (o.protected_payload::jsonb->>'attempt_id')::uuid
    JOIN ldc_comms.correspondence_item i ON i.correspondence_item_id = a.correspondence_item_id
    WHERE j.job_id = p_job AND j.state = 'running' AND j.work_kind = 'comms.reply.synthetic.v1'
      AND l.lease_id = p_lease AND l.worker_ref = session_user
      AND l.released_at IS NULL AND l.expires_at > v_now;
    RETURN v_detail;
END;
$$;

CREATE FUNCTION ldc_comms_api.finish_reply_attempt(
    p_job uuid, p_lease uuid, p_result text, p_delay integer
) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_ok boolean;
    v_attempt uuid;
    v_item uuid;
    v_state text;
BEGIN
    SELECT (o.protected_payload::jsonb->>'attempt_id')::uuid, (o.protected_payload::jsonb->>'item_id')::uuid
    INTO v_attempt, v_item
    FROM ldc_ops.background_job j
    JOIN ldc_ops.transactional_outbox o ON o.intent_id = j.intent_id
    WHERE j.job_id = p_job AND j.work_kind = 'comms.reply.synthetic.v1';

    v_ok := ldc_comms_api.finish_job(p_job, p_lease, p_result, p_delay);
    IF v_ok AND v_attempt IS NOT NULL THEN
        SELECT CASE state WHEN 'retry' THEN 'transient' WHEN 'succeeded' THEN 'delivered' ELSE state END
        INTO v_state FROM ldc_ops.background_job WHERE job_id = p_job;
        UPDATE ldc_comms.correspondence_attempt
        SET outcome = CASE WHEN v_state = 'suppressed' THEN 'failed' ELSE v_state END
        WHERE correspondence_attempt_id = v_attempt;
        UPDATE ldc_comms.correspondence_item
        SET delivery_finding = v_state
        WHERE correspondence_item_id = v_item;
    END IF;
    RETURN v_ok;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.submit_contact_inquiry(jsonb, uuid),
    ldc_comms_api.contact_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.prepare_reply_attempt(uuid, uuid),
    ldc_comms_api.finish_reply_attempt(uuid, uuid, text, integer)
TO ldc_worker_runtime;
RESET ROLE;
