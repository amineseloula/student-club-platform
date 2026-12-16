-- Task 010/011: shared service interfaces over the existing outbox, job and communication catalog.
SET LOCAL search_path = pg_catalog;
CREATE ROLE ldc_service_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_service_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_service AUTHORIZATION ldc_service_owner;
SET LOCAL ROLE ldc_service_owner;
REVOKE ALL ON SCHEMA ldc_service FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA ldc_service TO ldc_app_runtime, ldc_worker_runtime;
RESET ROLE;

GRANT USAGE ON SCHEMA ldc_ops, ldc_comms, ldc_identity, ldc_shared TO ldc_service_owner;
GRANT USAGE ON DOMAIN ldc_shared.language_code TO ldc_service_owner;

-- Hosted postgres can SET the identity owner but does not inherit its grants.
SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_app_runtime, ldc_service_owner;
GRANT EXECUTE ON FUNCTION ldc_access.current_actor(text, uuid, text, bigint, text) TO ldc_service_owner;
RESET ROLE;

GRANT SELECT, INSERT, UPDATE ON ldc_ops.transactional_outbox TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.transactional_outbox FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.transactional_outbox FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_ops.transactional_outbox FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON ldc_ops.background_job TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.background_job FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.background_job FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_ops.background_job FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON ldc_ops.job_attempt TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.job_attempt FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.job_attempt FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_ops.job_attempt FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON ldc_ops.worker_lease TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.worker_lease FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.worker_lease FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_ops.worker_lease FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON ldc_ops.idempotency_record TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.idempotency_record FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.idempotency_record FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_ops.idempotency_record FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT ON ldc_ops.delivery_deduplication TO ldc_service_owner;
CREATE POLICY service_select ON ldc_ops.delivery_deduplication FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_ops.delivery_deduplication FOR INSERT TO ldc_service_owner WITH CHECK (true);

GRANT INSERT ON ldc_shared.audit_event TO ldc_service_owner;
CREATE POLICY service_insert ON ldc_shared.audit_event FOR INSERT TO ldc_service_owner WITH CHECK (true);

GRANT INSERT ON ldc_shared.historical_actor TO ldc_service_owner;
CREATE POLICY service_insert ON ldc_shared.historical_actor FOR INSERT TO ldc_service_owner WITH CHECK (true);
GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_service_owner;
CREATE POLICY service_select ON ldc_shared.historical_actor FOR SELECT TO ldc_service_owner USING (true);

GRANT SELECT, INSERT, UPDATE ON ldc_comms.notification TO ldc_service_owner;
CREATE POLICY service_select ON ldc_comms.notification FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_comms.notification FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_comms.notification FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON ldc_comms.notification_delivery TO ldc_service_owner;
CREATE POLICY service_select ON ldc_comms.notification_delivery FOR SELECT TO ldc_service_owner USING (true);
CREATE POLICY service_insert ON ldc_comms.notification_delivery FOR INSERT TO ldc_service_owner WITH CHECK (true);
CREATE POLICY service_update ON ldc_comms.notification_delivery FOR UPDATE TO ldc_service_owner USING (true) WITH CHECK (true);

GRANT SELECT ON ldc_comms.notification_template_edition TO ldc_service_owner;
CREATE POLICY service_select ON ldc_comms.notification_template_edition FOR SELECT TO ldc_service_owner USING (true);

GRANT SELECT ON ldc_comms.notification_preference TO ldc_service_owner;
CREATE POLICY service_select ON ldc_comms.notification_preference FOR SELECT TO ldc_service_owner USING (true);

GRANT SELECT (person_id, access_standing, revoked_at, mailbox_confirmed_at, provider_namespace) ON ldc_identity.account_identity TO ldc_service_owner;
CREATE POLICY service_select ON ldc_identity.account_identity FOR SELECT TO ldc_service_owner USING (true);

CREATE INDEX idx_service_job_due ON ldc_ops.background_job (eligible_at, job_id)
    WHERE state IN ('queued', 'retry', 'running');
CREATE UNIQUE INDEX uk_service_open_lease ON ldc_ops.worker_lease(job_id) WHERE released_at IS NULL;

SET LOCAL ROLE ldc_service_owner;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- Synthetic jobs never run on a hosted tenant, even if the migration is later deployed.
CREATE FUNCTION ldc_service.synthetic_only() RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog AS $$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Synthetic services are closed';
    END IF;
END;
$$;

CREATE FUNCTION ldc_service.actor(p_identity jsonb) RETURNS jsonb
LANGUAGE sql VOLATILE SET search_path=pg_catalog AS $$
    SELECT ldc_access.current_actor(p_identity->>'issuer', (p_identity->>'subject')::uuid,
        p_identity->>'email', (p_identity->>'epoch')::bigint, p_identity->>'proof')
$$;

CREATE FUNCTION ldc_service.write_audit(
    p_person uuid, p_action text, p_type text, p_target uuid, p_correlation uuid, p_reason text
) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog AS $$
DECLARE
    historical_id uuid;
BEGIN
    INSERT INTO ldc_shared.historical_actor(historical_actor_id,actor_kind,authority_description,person_id)
    VALUES(gen_random_uuid(),'account','signed_current_actor',p_person)
    ON CONFLICT (person_id) WHERE person_id IS NOT NULL DO NOTHING
    RETURNING historical_actor_id INTO historical_id;
    IF NOT FOUND THEN
        SELECT historical_actor_id INTO STRICT historical_id
        FROM ldc_shared.historical_actor WHERE person_id=p_person;
    END IF;
    INSERT INTO ldc_shared.audit_event(audit_event_id,occurred_at,action,result,reason,
                                      subject_description,authority_exercised,historical_actor_id)
    VALUES(gen_random_uuid(),clock_timestamp(),p_action,'committed',p_reason,
           jsonb_build_object('version',1,'type',p_type,'id',p_target,'correlation',p_correlation)::text,
           'signed_self_scope',historical_id);
END;
$$;

CREATE FUNCTION ldc_service.audit_self(p_identity jsonb,p_correlation uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE who uuid;
BEGIN
    PERFORM ldc_service.synthetic_only();
    who := (ldc_service.actor(p_identity)->>'person_id')::uuid;
    IF who IS NULL OR p_correlation IS NULL THEN
        RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Identity denied';
    END IF;
    PERFORM ldc_service.write_audit(who,'inspect','person',who,p_correlation,'self_service');
END;
$$;

CREATE FUNCTION ldc_service.submit(p_identity jsonb,p_command jsonb,p_key uuid,p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    actor_data jsonb;
    person_ref uuid;
    event_ref uuid := (p_command->>'effect_id')::uuid;
    job_kind text := p_command->>'kind';
    available_at timestamptz := (p_command->>'eligible_at')::timestamptz;
    limit_count integer := (p_command->>'attempt_limit')::integer;
    channel_code text := p_command->>'channel';
    locale_code text := p_command->>'language';
    snapshot_ref uuid := (p_command->>'snapshot_id')::uuid;
    fingerprint text := encode(sha256(convert_to(p_command::text,'UTF8')),'hex');
    key_row ldc_ops.idempotency_record%ROWTYPE;
    saved_scope text := 'shared.synthetic.v1';
    effect_key text;
    intent_ref uuid;
    job_ref uuid;
    note_ref uuid;
    delivery_ref uuid;
    prior_payload jsonb;
    template_ref uuid;
    stored_payload jsonb;
BEGIN
    PERFORM ldc_service.synthetic_only();
    actor_data := ldc_service.actor(p_identity);
    IF actor_data IS NULL THEN RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Identity denied'; END IF;
    person_ref := (actor_data->>'person_id')::uuid;
    IF p_key IS NULL OR p_correlation IS NULL OR event_ref IS NULL
       OR job_kind IS NULL OR job_kind NOT IN ('foundation.ping.v1','notification.synthetic.v1')
       OR available_at IS NULL OR NOT isfinite(available_at)
       OR limit_count IS NULL OR limit_count NOT BETWEEN 1 AND 20
       OR (job_kind='notification.synthetic.v1' AND (channel_code IS NULL OR channel_code NOT IN ('in_app','email')
         OR locale_code IS NULL OR locale_code NOT IN ('en','fr','ar'))) THEN
        RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='Invalid service command';
    END IF;

    INSERT INTO ldc_ops.idempotency_record(record_id,operation_scope,requester_scope,request_key,input_fingerprint,expires_at)
    VALUES(gen_random_uuid(),saved_scope,person_ref::text,p_key::text,fingerprint,clock_timestamp()+interval '1 day')
    ON CONFLICT (operation_scope,requester_scope,request_key) DO NOTHING;
    SELECT * INTO STRICT key_row FROM ldc_ops.idempotency_record
      WHERE operation_scope=saved_scope AND requester_scope=person_ref::text AND request_key=p_key::text FOR UPDATE;
    IF key_row.input_fingerprint<>fingerprint OR key_row.expires_at<=clock_timestamp() THEN
        RAISE EXCEPTION USING ERRCODE='23505', MESSAGE='Idempotency conflict';
    END IF;
    IF key_row.outcome_ref IS NOT NULL THEN
        RETURN jsonb_build_object('job_id', key_row.outcome_ref, 'replayed', true);
    END IF;

    -- An effect remains unique even when another request key is supplied.
    effect_key := concat(person_ref,':',event_ref);
    INSERT INTO ldc_ops.transactional_outbox(intent_id,producer_module,event_kind,effect_ref,occurred_at,state)
    VALUES(gen_random_uuid(),'shared',job_kind,effect_key,clock_timestamp(),'pending')
    ON CONFLICT (producer_module,event_kind,effect_ref) DO NOTHING RETURNING intent_id INTO intent_ref;
    IF intent_ref IS NULL THEN
        SELECT o.intent_id, o.protected_payload::jsonb, j.job_id INTO STRICT intent_ref,prior_payload,job_ref
          FROM ldc_ops.transactional_outbox o JOIN ldc_ops.background_job j ON j.intent_id=o.intent_id
          WHERE o.producer_module='shared' AND o.event_kind=job_kind AND o.effect_ref=effect_key;
        IF prior_payload->>'fingerprint' IS DISTINCT FROM fingerprint THEN
            RAISE EXCEPTION USING ERRCODE='23505', MESSAGE='Effect conflict';
        END IF;
    ELSE
        IF job_kind='notification.synthetic.v1' THEN
            SELECT notification_template_edition_id INTO template_ref FROM ldc_comms.notification_template_edition
             WHERE purpose IN ('synthetic.optional.v1','synthetic.mandatory.v1')
               AND purpose=p_command->>'purpose' AND effective_from<=clock_timestamp()
             ORDER BY effective_from DESC LIMIT 1;
            IF template_ref IS NULL THEN
                RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='Template unavailable';
            END IF;
            IF snapshot_ref IS NOT NULL THEN
                -- A recipient snapshot alone cannot prove current original qualification.
                RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Restricted delivery requires current audience rules';
            END IF;
            note_ref := gen_random_uuid();
            delivery_ref := gen_random_uuid();
            INSERT INTO ldc_comms.notification(notification_id,created_at,outcome_description,read,
                 person_id,template_edition_id,language_code,outcome_occurrence)
            VALUES(note_ref,clock_timestamp(),'synthetic.notice',false,person_ref,template_ref,
                   locale_code::ldc_shared.language_code,event_ref::text);
            INSERT INTO ldc_comms.notification_delivery(notification_delivery_id,channel,delivery_outcome,notification_id)
            VALUES(delivery_ref,channel_code,'pending',note_ref);
        END IF;
        stored_payload := jsonb_strip_nulls(jsonb_build_object('version',1,'fingerprint',fingerprint,
                   'person',person_ref,'delivery_id',delivery_ref,
                   'event_kind', CASE WHEN job_kind='foundation.ping.v1'
                         AND p_command->'contract'->>'kind' IN ('membership.approved','membership.renewed',
                           'role.assigned','registration.confirmed','reservation.expired','payment.verified',
                           'waiver.approved','announcement.published','certificate.issued')
                         THEN p_command->'contract'->>'kind' END));
        UPDATE ldc_ops.transactional_outbox SET protected_payload=stored_payload::text WHERE intent_id=intent_ref;
        INSERT INTO ldc_ops.background_job(job_id,intent_id,work_kind,eligible_at,state,attempt_limit)
        VALUES(gen_random_uuid(),intent_ref,job_kind,available_at,'queued',limit_count) RETURNING job_id INTO job_ref;
        PERFORM ldc_service.write_audit(person_ref,'schedule','job',job_ref,p_correlation,'self_service');
    END IF;
    UPDATE ldc_ops.idempotency_record SET outcome_ref=job_ref::text WHERE record_id=key_row.record_id;
    RETURN jsonb_build_object('job_id',job_ref,'replayed',prior_payload IS NOT NULL);
END;
$$;

CREATE FUNCTION ldc_service.eligible_notification(p_delivery uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT n.recipient_snapshot_id IS NULL
       AND EXISTS(SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id=n.person_id
                    AND a.access_standing='active' AND a.revoked_at IS NULL
                    AND a.mailbox_confirmed_at<=statement_timestamp() AND a.provider_namespace IS NOT NULL)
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

CREATE FUNCTION ldc_service.inbox(p_identity jsonb,p_mark uuid,p_before timestamptz,p_id uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    a jsonb;
    who uuid;
    mark_id uuid;
BEGIN
    PERFORM ldc_service.synthetic_only();
    a := ldc_service.actor(p_identity);
    IF a IS NULL THEN RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Identity denied'; END IF;
    who := (a->>'person_id')::uuid;
    IF p_mark IS NOT NULL THEN
        UPDATE ldc_comms.notification n SET read=true,read_changed_at=COALESCE(n.read_changed_at,clock_timestamp())
        WHERE n.person_id=who AND n.notification_id=p_mark AND EXISTS(
          SELECT 1 FROM ldc_comms.notification_delivery d WHERE d.notification_id=n.notification_id
            AND d.channel='in_app' AND d.delivery_outcome='delivered'
            AND ldc_service.eligible_notification(d.notification_delivery_id))
        RETURNING n.notification_id INTO mark_id;
        RETURN jsonb_build_object('marked',mark_id IS NOT NULL);
    END IF;
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR ((p_before IS NULL) <> (p_id IS NULL)) THEN
        RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='Invalid inbox page';
    END IF;
    RETURN COALESCE((
       SELECT jsonb_agg(to_jsonb(page) ORDER BY created_at DESC,notification_id DESC) FROM (
          SELECT n.notification_id,n.created_at,n.read,n.language_code FROM ldc_comms.notification n
          JOIN ldc_comms.notification_delivery d ON d.notification_id=n.notification_id AND d.channel='in_app'
          WHERE n.person_id=who AND d.delivery_outcome='delivered'
            AND ldc_service.eligible_notification(d.notification_delivery_id)
            AND (p_before IS NULL OR (n.created_at,n.notification_id)<(p_before,p_id))
          ORDER BY n.created_at DESC,n.notification_id DESC LIMIT p_limit
       ) page
    ),'[]'::jsonb);
END;
$$;

CREATE FUNCTION ldc_service.cancel(p_identity jsonb,p_job uuid,p_correlation uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    a jsonb;
    job ldc_ops.background_job%ROWTYPE;
    payload jsonb;
    at_time timestamptz;
BEGIN
    PERFORM ldc_service.synthetic_only();
    a := ldc_service.actor(p_identity);
    IF a IS NULL OR p_correlation IS NULL THEN
        RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Identity denied';
    END IF;
    SELECT j.* INTO job FROM ldc_ops.background_job j JOIN ldc_ops.transactional_outbox o ON o.intent_id=j.intent_id
      WHERE j.job_id=p_job AND o.producer_module='shared' AND o.protected_payload::jsonb->>'person'=a->>'person_id'
      FOR UPDATE OF j;
    IF NOT FOUND OR job.state NOT IN ('queued','running','retry') THEN RETURN false; END IF;
    at_time := clock_timestamp();
    SELECT protected_payload::jsonb INTO payload FROM ldc_ops.transactional_outbox WHERE intent_id=job.intent_id;
    UPDATE ldc_ops.background_job SET state='cancelled' WHERE job_id=p_job;
    UPDATE ldc_ops.transactional_outbox SET state='cancelled' WHERE intent_id=job.intent_id;
    UPDATE ldc_ops.worker_lease SET released_at=at_time WHERE job_id=p_job AND released_at IS NULL;
    UPDATE ldc_ops.job_attempt SET outcome='cancelled',finished_at=at_time WHERE job_id=p_job AND finished_at IS NULL;
    UPDATE ldc_comms.notification_delivery SET delivery_outcome='cancelled',outcome_time=at_time
      WHERE notification_delivery_id=(payload->>'delivery_id')::uuid;
    PERFORM ldc_service.write_audit((a->>'person_id')::uuid,'cancel','job',p_job,p_correlation,'self_service');
    RETURN true;
END;
$$;

CREATE FUNCTION ldc_service.notification_history(p_identity jsonb,p_before timestamptz,p_id uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE who uuid;
BEGIN
    PERFORM ldc_service.synthetic_only();
    who := (ldc_service.actor(p_identity)->>'person_id')::uuid;
    IF who IS NULL THEN RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Identity denied'; END IF;
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR ((p_before IS NULL) <> (p_id IS NULL)) THEN
        RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='Invalid delivery history page';
    END IF;
    RETURN COALESCE((
       SELECT jsonb_agg(to_jsonb(page) ORDER BY created_at DESC,delivery_id DESC) FROM (
          SELECT d.notification_delivery_id AS delivery_id,n.notification_id,n.created_at,n.read,
                 d.channel,d.delivery_outcome,d.outcome_time
          FROM ldc_comms.notification n JOIN ldc_comms.notification_delivery d ON d.notification_id=n.notification_id
          JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id=n.template_edition_id
          WHERE n.person_id=who AND n.recipient_snapshot_id IS NULL
            AND t.purpose IN ('synthetic.optional.v1','synthetic.mandatory.v1')
            AND (p_before IS NULL OR (n.created_at,d.notification_delivery_id)<(p_before,p_id))
          ORDER BY n.created_at DESC,d.notification_delivery_id DESC LIMIT p_limit
       ) page
    ),'[]'::jsonb);
END;
$$;

CREATE FUNCTION ldc_service.claim(p_lease_seconds integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    job ldc_ops.background_job%ROWTYPE;
    at_time timestamptz;
    generation bigint;
    lease_ref uuid;
    payload jsonb;
BEGIN
    PERFORM ldc_service.synthetic_only();
    IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 1 AND 300 THEN
        RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='Invalid lease interval';
    END IF;
    FOR job IN
      SELECT j.* FROM ldc_ops.background_job j JOIN ldc_ops.transactional_outbox o ON o.intent_id=j.intent_id
      WHERE o.producer_module='shared' AND j.work_kind IN ('foundation.ping.v1','notification.synthetic.v1') AND
        ((j.state IN ('queued','retry') AND j.eligible_at<=clock_timestamp())
         OR (j.state='running' AND NOT EXISTS (
            SELECT 1 FROM ldc_ops.worker_lease l WHERE l.job_id=j.job_id AND l.released_at IS NULL
              AND l.expires_at>clock_timestamp())))
      ORDER BY j.eligible_at,j.job_id LIMIT 32 FOR UPDATE OF j SKIP LOCKED
    LOOP
        at_time := clock_timestamp();
        SELECT protected_payload::jsonb INTO payload FROM ldc_ops.transactional_outbox WHERE intent_id=job.intent_id;
        SELECT COALESCE(max(attempt_number),0)+1 INTO generation FROM ldc_ops.job_attempt WHERE job_id=job.job_id;
        UPDATE ldc_ops.worker_lease SET released_at=at_time WHERE job_id=job.job_id AND released_at IS NULL;
        UPDATE ldc_ops.job_attempt SET outcome='abandoned',finished_at=at_time WHERE job_id=job.job_id AND finished_at IS NULL;
        IF generation>job.attempt_limit THEN
            UPDATE ldc_ops.background_job SET state='failed' WHERE job_id=job.job_id;
            UPDATE ldc_ops.transactional_outbox SET state='failed' WHERE intent_id=job.intent_id;
            UPDATE ldc_comms.notification_delivery SET delivery_outcome='failed',outcome_time=at_time
              WHERE notification_delivery_id=(payload->>'delivery_id')::uuid;
            CONTINUE;
        END IF;
        lease_ref := gen_random_uuid();
        INSERT INTO ldc_ops.worker_lease(lease_id,job_id,lease_generation,worker_ref,acquired_at,expires_at)
        VALUES(lease_ref,job.job_id,generation,session_user,at_time,at_time+make_interval(secs=>p_lease_seconds));
        INSERT INTO ldc_ops.job_attempt(attempt_id,job_id,attempt_number,started_at,outcome)
        VALUES(gen_random_uuid(),job.job_id,generation,at_time,'running');
        UPDATE ldc_ops.background_job SET state='running' WHERE job_id=job.job_id;
        RETURN jsonb_strip_nulls(jsonb_build_object('job_id',job.job_id,'lease_id',lease_ref,'attempt',generation,
            'kind',job.work_kind,'version',payload->'version','delivery_id',payload->'delivery_id'));
    END LOOP;
    RETURN NULL;
END;
$$;

CREATE FUNCTION ldc_service.prepare_delivery(p_job uuid,p_lease uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    detail jsonb;
BEGIN
    PERFORM ldc_service.synthetic_only();
    SELECT jsonb_build_object('delivery_id',d.notification_delivery_id,'channel',d.channel,'language',n.language_code,
          'eligible',COALESCE(ldc_service.eligible_notification(d.notification_delivery_id),false))
    INTO detail
    FROM ldc_ops.background_job j JOIN ldc_ops.worker_lease l ON l.job_id=j.job_id
    JOIN ldc_ops.transactional_outbox o ON o.intent_id=j.intent_id
    JOIN ldc_comms.notification_delivery d ON d.notification_delivery_id=(o.protected_payload::jsonb->>'delivery_id')::uuid
    JOIN ldc_comms.notification n ON n.notification_id=d.notification_id
    WHERE j.job_id=p_job AND j.state='running' AND l.lease_id=p_lease
      AND l.worker_ref=session_user AND l.released_at IS NULL AND l.expires_at>clock_timestamp();
    RETURN detail;
END;
$$;

CREATE FUNCTION ldc_service.finish(p_job uuid,p_lease uuid,p_result text,p_delay integer)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE
    job ldc_ops.background_job%ROWTYPE;
    lease ldc_ops.worker_lease%ROWTYPE;
    at_time timestamptz;
    next_state text;
    delivery_ref uuid;
    final_result text := p_result;
BEGIN
    PERFORM ldc_service.synthetic_only();
    IF p_result IS NULL OR p_result NOT IN ('succeeded','suppressed','transient','terminal','uncertain')
       OR p_delay IS NULL OR p_delay NOT BETWEEN 0 AND 3600 THEN
        RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='Invalid worker outcome';
    END IF;
    SELECT * INTO job FROM ldc_ops.background_job WHERE job_id=p_job FOR UPDATE;
    IF NOT FOUND OR job.state<>'running' THEN RETURN false; END IF;
    SELECT * INTO lease FROM ldc_ops.worker_lease WHERE lease_id=p_lease AND job_id=p_job AND worker_ref=session_user;
    at_time := clock_timestamp();
    IF NOT FOUND OR lease.released_at IS NOT NULL OR lease.expires_at<=at_time THEN RETURN false; END IF;
    SELECT (protected_payload::jsonb->>'delivery_id')::uuid INTO delivery_ref
      FROM ldc_ops.transactional_outbox WHERE intent_id=job.intent_id;
    IF final_result='succeeded' AND delivery_ref IS NOT NULL
       AND ldc_service.eligible_notification(delivery_ref) IS NOT TRUE THEN final_result := 'suppressed'; END IF;
    next_state := CASE
        WHEN final_result='transient' AND lease.lease_generation<job.attempt_limit THEN 'retry'
        WHEN final_result IN ('succeeded','suppressed','uncertain') THEN final_result
        ELSE 'failed' END;
    UPDATE ldc_ops.job_attempt SET outcome=final_result,finished_at=at_time,
      redacted_error=CASE WHEN final_result IN ('transient','terminal','uncertain') THEN final_result END
      WHERE job_id=p_job AND attempt_number=lease.lease_generation;
    UPDATE ldc_ops.worker_lease SET released_at=at_time WHERE lease_id=p_lease;
    UPDATE ldc_ops.background_job SET state=next_state,
      eligible_at=CASE WHEN next_state='retry' THEN at_time+make_interval(secs=>p_delay) ELSE eligible_at END
      WHERE job_id=p_job;
    UPDATE ldc_ops.transactional_outbox SET state=CASE WHEN next_state='retry' THEN 'pending' ELSE next_state END
      WHERE intent_id=job.intent_id;
    IF delivery_ref IS NOT NULL AND next_state<>'retry' THEN
        IF next_state='succeeded' THEN
            INSERT INTO ldc_ops.delivery_deduplication(receipt_id,delivery_id,dispatch_key,outcome)
              VALUES(gen_random_uuid(),delivery_ref,'synthetic:'||delivery_ref::text,'delivered')
              ON CONFLICT (dispatch_key) DO NOTHING;
        END IF;
        UPDATE ldc_comms.notification_delivery
           SET delivery_outcome=CASE WHEN next_state='succeeded' THEN 'delivered' ELSE next_state END,
               submitted_at=CASE WHEN next_state='succeeded' THEN at_time ELSE submitted_at END,outcome_time=at_time
           WHERE notification_delivery_id=delivery_ref;
    END IF;
    RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION ldc_service.submit(jsonb,jsonb,uuid,uuid),
    ldc_service.cancel(jsonb,uuid,uuid),ldc_service.inbox(jsonb,uuid,timestamptz,uuid,integer),
    ldc_service.notification_history(jsonb,timestamptz,uuid,integer),
    ldc_service.audit_self(jsonb,uuid) TO ldc_app_runtime;
GRANT EXECUTE ON FUNCTION ldc_service.claim(integer),
    ldc_service.prepare_delivery(uuid,uuid),ldc_service.finish(uuid,uuid,text,integer) TO ldc_worker_runtime;
RESET ROLE;
