"""Exercise 054/055 registration history and publication repair on the native runner's disposable DB."""

import json
import subprocess
import sys
from uuid import UUID, uuid4


def verify_cutover(baseline, cutover, psql, test_env, backend):
    def worker_once():
        # A new application worker process each time also exercises restart and durable dedupe.
        result = subprocess.run(
            [sys.executable, "-B", "-m", "app.workers", "--once"],
            cwd=backend,
            env={**test_env, "LDC_WORKER_DATABASE_URL": test_env["LDC_TEST_WORKER_URL"]},
            capture_output=True,
            check=True,
            timeout=30,
        )
        return b"No due work." in result.stdout

    def drain():
        for _ in range(24):
            if worker_once():
                return
        raise AssertionError("The synthetic queue did not drain")

    def registration(standing="confirmed"):
        reg = uuid4()
        psql(f"""
            INSERT INTO ldc_event.event_registration(event_registration_id, requested_at, registration_standing,
                eligibility_finding, confirmed_at, event_id, admission_policy_id, event_schedule_id, student_identity_id)
            SELECT '{reg}', requested_at, '{standing}', eligibility_finding, confirmed_at, event_id,
                admission_policy_id, event_schedule_id, student_identity_id
            FROM ldc_event.event_registration WHERE event_registration_id = '00000000-0000-4000-8000-000000050311';
        """)
        return reg

    def stage(reg, revision=None):
        payload = {"source_kind": "event_registration", "source_id": str(reg)}
        if revision:
            payload["registration_revision"] = revision
        return json.loads(
            psql(f"SELECT ldc_comms_api.stage_notice(NULL, '{json.dumps(payload)}', gen_random_uuid())")
        )

    def deliveries(notice):
        return json.loads(
            psql(f"""
            SELECT jsonb_object_agg(d.channel, jsonb_build_array(d.notification_delivery_id,
                d.delivery_outcome, j.job_id, j.state,
                (SELECT count(*) FROM ldc_ops.job_attempt a WHERE a.job_id = j.job_id),
                (SELECT count(*) FROM ldc_ops.delivery_deduplication r WHERE r.delivery_id = d.notification_delivery_id)))
            FROM ldc_comms.notification_delivery d JOIN ldc_ops.transactional_outbox o
                ON o.effect_ref = d.notification_delivery_id::text
            JOIN ldc_ops.background_job j USING(intent_id)
            WHERE d.notification_id = '{UUID(notice)}';
        """)
        )

    def cancel(reg):
        psql(f"""UPDATE ldc_event.event_registration SET registration_standing = 'cancelled',
                     cancelled_at = clock_timestamp() WHERE event_registration_id = '{reg}'""")

    completed = registration()
    complete_notice = stage(completed)["notification_id"]
    drain()
    partial = registration()
    partial_notice = stage(partial)["notification_id"]
    assert not worker_once()
    pending, obsolete = registration(), registration()
    pending_notice = stage(pending)["notification_id"]
    obsolete_notice = stage(obsolete)["notification_id"]
    cancel(obsolete)
    ambiguous = registration("waiting")
    ambiguous_notice = stage(ambiguous)["notification_id"]
    cases = [(completed, complete_notice, 2), (partial, partial_notice, 1), (pending, pending_notice, 0)]
    before = {notice: deliveries(notice) for _, notice, _ in cases}
    for _, notice, sent in cases:
        assert sum(row[1] == "delivered" for row in before[notice].values()) == sent

    psql(cutover[55].read_bytes())
    if baseline == 55:
        # Reproduce the second occurrence already staged by a running 055 application.
        sibling = stage(partial)["notification_id"]
        assert sibling != partial_notice
        ambiguous_sibling = stage(ambiguous)["notification_id"]
        prior_failure = seed_failed_publication(psql)
        attempts_query = f"""SELECT jsonb_agg(to_jsonb(a) ORDER BY a.attempt_number) FROM ldc_ops.job_attempt a
                             WHERE a.job_id = '{prior_failure}'"""
        recorded_attempts = json.loads(psql(attempts_query))
        assert len(recorded_attempts) == 5

    psql(cutover[56].read_bytes())
    if baseline == 55:
        assert (
            psql(f"""SELECT e.release_stage, e.scheduled_for IS NULL, a.invalidated_at IS NOT NULL,
                    j.state, o.state FROM ldc_comms.announcement_schedule_approval a
                JOIN ldc_comms.announcement_edition e USING(announcement_edition_id)
                JOIN ldc_ops.transactional_outbox o ON o.effect_ref = a.announcement_schedule_approval_id::text
                JOIN ldc_ops.background_job j USING(intent_id) WHERE j.job_id = '{prior_failure}'""")
            == "archived|t|t|failed|failed"
        )
        assert json.loads(psql(attempts_query)) == recorded_attempts

    for reg, notice, _ in cases:
        for _ in range(2):
            replay = stage(reg)
            assert replay["notification_id"] == notice and replay["replayed"] and not replay["deliveries"]
        assert deliveries(notice) == before[notice]

    historical_revision = psql(f"""SELECT split_part(occurrence, ':', 3) || ':' || split_part(occurrence, ':', 4)
        FROM ldc_comms_api.registration_notice_history WHERE legacy_notice_id = '{UUID(obsolete_notice)}'""")
    previous = stage(obsolete, historical_revision)
    assert previous["notification_id"] == obsolete_notice and previous["outcome"] == "registration.confirmed"
    current = stage(obsolete)
    assert current["notification_id"] != obsolete_notice and current["outcome"] == "registration.cancelled"
    assert (
        psql(f"""SELECT occurrence IS NULL FROM ldc_comms_api.registration_notice_history
                    WHERE legacy_notice_id = '{UUID(ambiguous_notice)}'""")
        == "t"
    )
    psql(f"""DO $$ BEGIN
        PERFORM ldc_comms_api.stage_notice(NULL, jsonb_build_object('source_kind', 'event_registration',
            'source_id', '{ambiguous}'), gen_random_uuid());
        RAISE EXCEPTION 'Ambiguous current transition was staged';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'conflict' THEN RAISE; END IF;
    END $$;""")
    drain()
    for reg, notice, _ in cases:
        final = deliveries(notice)
        for channel, row in final.items():
            assert row[0] == before[notice][channel][0] and row[2] == before[notice][channel][2]
            outcome, job_state, attempts, receipts = row[1], *row[3:]
            assert (outcome, job_state, attempts, receipts) == ("delivered", "succeeded", 1, 1)
        assert stage(reg)["notification_id"] == notice
    assert all(r[1] == "suppressed" and r[5] == 0 for r in deliveries(obsolete_notice).values())
    assert all(r[1] == "suppressed" and r[5] == 0 for r in deliveries(ambiguous_notice).values())
    assert all(r[1] == "delivered" and r[5] == 1 for r in deliveries(current["notification_id"]).values())
    if baseline == 55:
        for duplicate in (sibling, ambiguous_sibling):
            assert all(r[1] == "suppressed" and r[5] == 0 for r in deliveries(duplicate).values())

    cancel(completed)
    subsequent = stage(completed)
    assert subsequent["notification_id"] != complete_notice and not subsequent["replayed"]
    drain()
    assert all(r[1] == "delivered" and r[5] == 1 for r in deliveries(subsequent["notification_id"]).values())
    assert worker_once()
    print(
        f"PASS populated {baseline:03d} to 056: pending, partial, completed, obsolete, ambiguous, replay, transition and restart"
    )


def seed_failed_publication(psql):
    """A recorded terminal 055 job whose immutable approval still appears active."""
    announcement, edition, approval, intent, job = (uuid4() for _ in range(5))
    psql(f"""
        INSERT INTO ldc_comms.announcement(announcement_id, created_at, editorial_title)
        VALUES ('{announcement}', now(), 'Historical synthetic schedule');
        INSERT INTO ldc_comms.announcement_edition(announcement_edition_id, release_stage, scheduled_for, pinned, announcement_id)
        VALUES ('{edition}', 'scheduled', now(), false, '{announcement}');
        INSERT INTO ldc_comms.announcement_schedule_approval(announcement_schedule_approval_id,
            announcement_edition_id, approver_actor_id, approved_at, scheduled_for)
        SELECT '{approval}', '{edition}', historical_actor_id, now() - interval '1 day', now()
        FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1;
        INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload)
        VALUES ('{intent}', 'communications', 'announcement.publish.synthetic.v1', '{approval}', now(), 'failed', '{{}}');
        INSERT INTO ldc_ops.background_job(job_id, intent_id, work_kind, eligible_at, state, attempt_limit)
        VALUES ('{job}', '{intent}', 'announcement.publish.synthetic.v1', now(), 'failed', 5);
        INSERT INTO ldc_ops.job_attempt(attempt_id, job_id, attempt_number, started_at, finished_at, outcome)
        SELECT gen_random_uuid(), '{job}', n, now() - (6-n)*interval '2 minutes',
               now() - (6-n)*interval '2 minutes' + interval '1 minute', 'abandoned'
        FROM generate_series(1, 5) AS n;
    """)
    return job
