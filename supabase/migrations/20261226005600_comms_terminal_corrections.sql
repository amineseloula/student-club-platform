-- Package C 056. Preserve historical receipt identity across registration revisioning.
SET LOCAL search_path = pg_catalog;
-- Serialize the cutover against staging, claims, capture and authoritative fixture transitions.
LOCK TABLE ldc_event.event_registration, ldc_comms.notification, ldc_comms.notification_delivery,
    ldc_ops.background_job, ldc_ops.job_attempt, ldc_ops.transactional_outbox IN SHARE ROW EXCLUSIVE MODE;

CREATE TABLE ldc_comms_api.registration_notice_history (
    legacy_notice_id uuid PRIMARY KEY REFERENCES ldc_comms.notification(notification_id),
    occurrence text,
    revision_notice_id uuid UNIQUE REFERENCES ldc_comms.notification(notification_id)
);
CREATE INDEX registration_notice_history_occurrence ON ldc_comms_api.registration_notice_history(occurrence)
    WHERE occurrence IS NOT NULL;

-- 054 retained the registration reference and outcome, but not the transition timestamp.
-- Bind only a matching dated fact that already existed when this recipient's notice was created.
-- The generic 'updated' label cannot identify a particular standing. NULL records that uncertainty.
WITH historical AS (
    SELECT n.notification_id, n.person_id, n.outcome_occurrence,
        CASE
            WHEN si.person_id = n.person_id AND n.outcome_description = 'registration.confirmed'
                AND er.confirmed_at BETWEEN er.requested_at AND n.created_at
                AND (er.cancelled_at IS NULL OR n.created_at < er.cancelled_at)
            THEN 'confirmed:' || extract(epoch FROM er.confirmed_at)::text
            WHEN si.person_id = n.person_id AND n.outcome_description = 'registration.cancelled'
                AND er.cancelled_at BETWEEN er.requested_at AND n.created_at
                AND (er.confirmed_at IS NULL OR er.confirmed_at <= er.cancelled_at)
            THEN 'cancelled:' || extract(epoch FROM er.cancelled_at)::text
        END AS revision
    FROM ldc_comms.notification n
    JOIN ldc_event.event_registration er USING (event_registration_id)
    JOIN ldc_identity.student_identity si USING (student_identity_id)
    WHERE n.outcome_occurrence = 'event_registration:' || er.event_registration_id
), candidates AS (
    SELECT h.*, h.outcome_occurrence || ':' || h.revision AS occurrence,
           count(*) OVER (PARTITION BY h.person_id, h.outcome_occurrence) AS legacy_count
    FROM historical h
)
INSERT INTO ldc_comms_api.registration_notice_history(legacy_notice_id, occurrence, revision_notice_id)
SELECT h.notification_id, CASE WHEN h.legacy_count = 1 THEN h.occurrence END, n.notification_id
FROM candidates h LEFT JOIN ldc_comms.notification n
    ON h.legacy_count = 1 AND n.person_id = h.person_id AND n.outcome_occurrence = h.occurrence;

-- A 055 database may already have staged both keys. Elect a single dispatch per
-- channel without moving deliveries or rewriting prior attempts. An unfinished capture
-- must go through the existing uncertain-outcome recovery, never a second send.
CREATE TABLE ldc_comms_api.registration_duplicate_delivery (
    delivery_id uuid PRIMARY KEY REFERENCES ldc_comms.notification_delivery(notification_delivery_id)
);
WITH ranked AS (
    SELECT d.notification_delivery_id, d.delivery_outcome,
           row_number() OVER (PARTITION BY h.legacy_notice_id, d.channel ORDER BY
               CASE WHEN d.delivery_outcome IN ('delivered','uncertain') THEN 0
                    WHEN EXISTS (
                        SELECT 1 FROM ldc_ops.transactional_outbox o JOIN ldc_ops.background_job j USING (intent_id)
                        JOIN ldc_ops.job_attempt a USING (job_id)
                        WHERE o.producer_module = 'communications' AND o.effect_ref = d.notification_delivery_id::text
                          AND a.outcome = 'capturing' AND a.finished_at IS NULL
                    ) THEN 1
                    WHEN d.delivery_outcome = 'failed' THEN 2
                    WHEN d.delivery_outcome = 'pending' THEN 3 ELSE 4 END,
               (d.notification_id = h.legacy_notice_id) DESC, d.notification_delivery_id) AS dispatch_order
    FROM ldc_comms_api.registration_notice_history h JOIN ldc_comms.notification_delivery d
        ON d.notification_id IN (h.legacy_notice_id, h.revision_notice_id)
    WHERE h.revision_notice_id IS NOT NULL
)
INSERT INTO ldc_comms_api.registration_duplicate_delivery
SELECT notification_delivery_id FROM ranked WHERE dispatch_order > 1 AND delivery_outcome = 'pending';

REVOKE ALL ON ldc_comms_api.registration_notice_history, ldc_comms_api.registration_duplicate_delivery FROM PUBLIC;
GRANT SELECT ON ldc_comms_api.registration_notice_history, ldc_comms_api.registration_duplicate_delivery TO ldc_comms_owner;
SET LOCAL ROLE ldc_comms_owner;

-- An old generic outcome has no standing or transition time of its own. Hold a
-- potentially identical current request, including one already staged by 055.
CREATE FUNCTION ldc_comms_api.unresolved_registration(p_registration uuid, p_person uuid, p_outcome text)
RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_comms_api.registration_notice_history h
        JOIN ldc_comms.notification n ON n.notification_id = h.legacy_notice_id
        JOIN ldc_event.event_registration er ON er.event_registration_id = n.event_registration_id
        WHERE h.occurrence IS NULL AND n.event_registration_id = p_registration AND n.person_id = p_person
          AND n.outcome_description = p_outcome
          AND n.created_at >= CASE er.registration_standing WHEN 'confirmed' THEN er.confirmed_at
                              WHEN 'cancelled' THEN er.cancelled_at ELSE er.requested_at END
    );
$$;
REVOKE ALL ON FUNCTION ldc_comms_api.unresolved_registration(uuid, uuid, text) FROM PUBLIC;

CREATE OR REPLACE FUNCTION ldc_comms_api.stage_notice(
    p_identity jsonb, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_caller uuid;
    v_now timestamptz := clock_timestamp();
    v_source_kind text := p_body->>'source_kind';
    v_source_id uuid := (p_body->>'source_id')::uuid;
    v_person uuid;
    v_outcome text;
    v_purpose text;
    v_locale ldc_shared.language_code;
    v_template uuid;
    v_note_id uuid;
    v_ver_dec uuid; v_mem_dec uuid; v_pay_ver uuid; v_wav_dec uuid;
    v_reg_id uuid; v_res_id uuid; v_wl_id uuid; v_ref_id uuid;
    v_created_deliveries jsonb;
    v_channels jsonb := coalesce(p_body->'channels', '["in_app","email"]'::jsonb);
    v_sibling uuid;
    v_replayed boolean;
    v_revision text;
    v_request_kind text;
    v_finding text;
    v_occurrence text;
    v_obl_id uuid;
BEGIN
    IF p_identity IS NOT NULL THEN
        v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.notice.stage');
        v_caller := (v_actor->>'person_id')::uuid;
    END IF;
    IF p_correlation IS NULL OR v_source_kind IS NULL OR v_source_id IS NULL THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;

    -- Resolve authentic source entity and true recipient.
    IF v_source_kind = 'verification_decision' THEN
        SELECT s.person_id, d.finding INTO v_person, v_finding
        FROM ldc_identity.verification_decision d
        JOIN ldc_identity.verification_request r ON r.verification_request_id = d.verification_request_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = r.student_identity_id
        WHERE d.verification_decision_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_ver_dec := v_source_id;
        v_purpose := 'account.verification.v1';
        v_outcome := CASE WHEN v_finding = 'verified' THEN 'student_verification.verified' ELSE 'student_verification.rejected' END;

    ELSIF v_source_kind = 'membership_decision' THEN
        SELECT s.person_id, d.outcome, r.request_kind INTO v_person, v_finding, v_request_kind
        FROM ldc_identity.membership_decision d
        JOIN ldc_identity.membership_request r ON r.membership_request_id = d.membership_request_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = r.student_identity_id
        WHERE d.membership_decision_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_mem_dec := v_source_id;
        v_purpose := 'account.membership.v1';
        v_outcome := CASE WHEN v_finding = 'approved' AND v_request_kind = 'renewal' THEN 'membership.renewed'
                          WHEN v_finding = 'approved' THEN 'membership.approved' ELSE 'membership.rejected' END;

    ELSIF v_source_kind = 'payment_verification' THEN
        SELECT pr.payer_person_id, pv.finding INTO v_person, v_finding
        FROM ldc_finance.payment_verification pv
        JOIN ldc_finance.payment_receipt pr ON pr.payment_receipt_id = pv.payment_receipt_id
        WHERE pv.payment_verification_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_pay_ver := v_source_id;
        v_purpose := 'finance.payment_verification.v1';
        v_outcome := CASE WHEN v_finding = 'verified' THEN 'payment.verified' ELSE 'payment.verification_rejected' END;

    ELSIF v_source_kind = 'waiver_decision' THEN
        SELECT wd.decision, wp.obligation_id INTO v_finding, v_obl_id
        FROM ldc_finance.waiver_decision wd
        JOIN ldc_finance.waiver_proposal wp ON wp.waiver_proposal_id = wd.waiver_proposal_id
        WHERE wd.waiver_decision_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        SELECT coalesce(
            (SELECT si.person_id FROM ldc_identity.annual_membership am
             JOIN ldc_identity.membership_identity mi ON mi.membership_identity_id = am.membership_identity_id
             JOIN ldc_identity.student_identity si ON si.student_identity_id = mi.student_identity_id
             WHERE am.annual_membership_id = o.annual_membership_id),
            (SELECT si.person_id FROM ldc_event.event_registration er
             JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
             WHERE er.event_registration_id = o.event_registration_id)
        ) INTO v_person
        FROM ldc_finance.financial_obligation o WHERE o.financial_obligation_id = v_obl_id;
        IF v_person IS NULL THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_wav_dec := v_source_id;
        v_purpose := 'finance.waiver.v1';
        v_outcome := CASE WHEN v_finding = 'approved' THEN 'waiver.approved' ELSE 'waiver.rejected' END;

    ELSIF v_source_kind IN ('refund_review', 'refund_decision') THEN
        IF v_source_kind = 'refund_review' THEN
            SELECT rr.refund_review_id, rr.obligation_id INTO v_ref_id, v_obl_id
            FROM ldc_finance.refund_review rr WHERE rr.refund_review_id = v_source_id;
        ELSE
            SELECT rr.refund_review_id, rr.obligation_id INTO v_ref_id, v_obl_id
            FROM ldc_finance.refund_decision rd JOIN ldc_finance.refund_review rr USING (refund_review_id)
            WHERE rd.refund_decision_id = v_source_id;
        END IF;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        SELECT coalesce(
            (SELECT si.person_id FROM ldc_identity.annual_membership am
             JOIN ldc_identity.membership_identity mi ON mi.membership_identity_id = am.membership_identity_id
             JOIN ldc_identity.student_identity si ON si.student_identity_id = mi.student_identity_id
             WHERE am.annual_membership_id = o.annual_membership_id),
            (SELECT si.person_id FROM ldc_event.event_registration er
             JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
             WHERE er.event_registration_id = o.event_registration_id)
        ) INTO v_person
        FROM ldc_finance.financial_obligation o WHERE o.financial_obligation_id = v_obl_id;
        IF v_person IS NULL THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_purpose := 'finance.refund_review.v1';
        v_outcome := CASE WHEN v_source_kind = 'refund_review' THEN 'refund_review.opened'
                          ELSE 'refund_review.updated' END;

    ELSIF v_source_kind = 'event_registration' THEN
        SELECT si.person_id, er.registration_standing, ldc_comms_api.registration_revision(er.event_registration_id)
        INTO v_person, v_finding, v_revision
        FROM ldc_event.event_registration er
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE er.event_registration_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_reg_id := v_source_id;
        v_purpose := 'event.registration.v1';
        v_outcome := CASE WHEN v_finding = 'confirmed' THEN 'registration.confirmed'
                          WHEN v_finding = 'cancelled' THEN 'registration.cancelled'
                          ELSE 'registration.updated' END;

    ELSIF v_source_kind = 'seat_reservation' THEN
        SELECT si.person_id, sr.event_registration_id, sr.release_basis INTO v_person, v_reg_id, v_finding
        FROM ldc_event.seat_reservation sr
        JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE sr.seat_reservation_id = v_source_id AND sr.released_at IS NOT NULL;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_res_id := v_source_id;
        v_purpose := 'event.reservation_expiry.v1';
        v_outcome := 'reservation.expired';

    ELSIF v_source_kind = 'waitlist_entry' THEN
        SELECT si.person_id, wl.event_registration_id INTO v_person, v_reg_id
        FROM ldc_event.waitlist_entry wl
        JOIN ldc_event.event_registration er ON er.event_registration_id = wl.event_registration_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE wl.waitlist_entry_id = v_source_id AND wl.promoted_at IS NOT NULL;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_wl_id := v_source_id;
        v_purpose := 'event.waitlist_promotion.v1';
        v_outcome := 'waitlist.promoted';
    ELSE
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;

    -- Authorize caller: either self (read-own-event) or authorized communications publisher.
    IF p_identity IS NOT NULL AND v_caller <> v_person
       AND NOT ldc_comms_api.has_permission(v_actor, p_identity->>'aal', 'communications.publish', 'publish', 'announcement') THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;

    -- Stable event identity across template changes and caller retries.
    v_occurrence := v_source_kind || ':' || v_source_id::text;
    IF v_source_kind = 'event_registration' THEN
        IF v_revision IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input','22023'); END IF;
        v_occurrence := v_occurrence || ':' || coalesce(p_body->>'registration_revision', v_revision);
    END IF;
    PERFORM pg_advisory_xact_lock(51, hashtext(v_occurrence));
    -- A proven pre-055 occurrence remains the primary notice even if 055 already
    -- staged a second copy. Both original rows and all channel receipts stay intact.
    SELECT n.notification_id, n.outcome_description, h.revision_notice_id
    INTO v_note_id, v_finding, v_sibling
    FROM ldc_comms.notification n
    LEFT JOIN ldc_comms_api.registration_notice_history h ON h.legacy_notice_id = n.notification_id
    WHERE n.person_id = v_person AND (n.outcome_occurrence = v_occurrence OR h.occurrence = v_occurrence)
    ORDER BY (h.occurrence IS NOT NULL) DESC, n.created_at, n.notification_id LIMIT 1;
    v_replayed := FOUND;
    IF v_sibling IS NOT NULL THEN
        SELECT coalesce(jsonb_agg(channel), '[]'::jsonb) INTO v_channels
        FROM jsonb_array_elements_text(v_channels) requested(channel)
        WHERE NOT EXISTS (
            SELECT 1 FROM ldc_comms.notification_delivery d
            WHERE d.notification_id = v_sibling AND d.channel = requested.channel
        );
    END IF;
    IF v_source_kind = 'event_registration' AND coalesce(p_body->>'registration_revision', v_revision) = v_revision
       AND ldc_comms_api.unresolved_registration(v_source_id, v_person, v_outcome) THEN
        -- No evidence distinguishes this request from the unresolved historical fact.
        PERFORM ldc_comms_api.raise_err('conflict');
    END IF;

    IF v_replayed THEN
        v_outcome := v_finding;
    ELSIF p_body->>'registration_revision' IS DISTINCT FROM v_revision AND p_body ? 'registration_revision' THEN
        PERFORM ldc_comms_api.raise_err('conflict');
    END IF;
    IF NOT v_replayed THEN
        SELECT notification_template_edition_id INTO v_template
        FROM ldc_comms.notification_template_edition
        WHERE purpose = v_purpose AND effective_from <= v_now
        ORDER BY effective_from DESC LIMIT 1;
        IF v_template IS NULL THEN PERFORM ldc_comms_api.raise_err('template_unavailable'); END IF;

        SELECT coalesce(preferred_language_code, 'en'::ldc_shared.language_code) INTO v_locale
        FROM ldc_identity.person WHERE person_id = v_person;
        INSERT INTO ldc_comms.notification(
            notification_id, created_at, outcome_description, read, person_id, template_edition_id, language_code,
            verification_decision_id, membership_decision_id, payment_verification_id, waiver_decision_id,
            event_registration_id, seat_reservation_id, waitlist_entry_id, refund_review_id, outcome_occurrence
        ) VALUES (
            gen_random_uuid(), v_now, v_outcome, false, v_person, v_template, v_locale,
            v_ver_dec, v_mem_dec, v_pay_ver, v_wav_dec, v_reg_id, v_res_id, v_wl_id, v_ref_id, v_occurrence
        ) RETURNING notification_id INTO v_note_id;
    END IF;

    v_created_deliveries := ldc_comms_api.stage_channels(
        v_note_id, v_person, v_channels, v_now
    );
    IF v_caller IS NOT NULL AND (NOT v_replayed OR jsonb_array_length(v_created_deliveries) <> 0) THEN
        PERFORM ldc_service.write_audit(v_caller, 'comms.notice.staged', 'notification',
            v_note_id, p_correlation, v_outcome, CASE WHEN v_caller = v_person THEN 'self' ELSE 'communications.publish' END);
    END IF;
    RETURN jsonb_build_object('notification_id', v_note_id, 'outcome', v_outcome, 'replayed', v_replayed,
                              'registration_revision', coalesce(p_body->>'registration_revision', v_revision),
                              'deliveries', v_created_deliveries);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_comms_api.eligible_delivery(
    p_delivery uuid, p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE
    v_row record;
    v_edition uuid;
BEGIN
    SELECT d.notification_delivery_id, d.channel, n.person_id, n.template_edition_id,
           n.recipient_snapshot_id, n.reminder_occurrence_id, n.outcome_description,
           coalesce(h.occurrence, n.outcome_occurrence) AS outcome_occurrence, n.event_registration_id, t.essential
    INTO v_row
    FROM ldc_comms.notification_delivery d
    JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
    LEFT JOIN ldc_comms_api.registration_notice_history h ON h.legacy_notice_id = n.notification_id
    JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id = n.template_edition_id
    WHERE d.notification_delivery_id = p_delivery;
    IF NOT FOUND THEN RETURN false; END IF;

    IF ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', v_row.person_id, p_at) IS NOT TRUE THEN
        RETURN false;
    END IF;

    IF EXISTS (SELECT 1 FROM ldc_comms_api.registration_duplicate_delivery WHERE delivery_id = p_delivery) THEN
        RETURN false;
    END IF;
    IF v_row.outcome_occurrence LIKE 'event_registration:%'
       AND (v_row.outcome_occurrence IS DISTINCT FROM ('event_registration:' || v_row.event_registration_id || ':' ||
           ldc_comms_api.registration_revision(v_row.event_registration_id)) OR
           ldc_comms_api.unresolved_registration(v_row.event_registration_id, v_row.person_id, v_row.outcome_description)) THEN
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

-- Called with a terminal job. The existing 055 approval trigger archives the exact
-- scheduled edition and clears its date. A replacement approval has its own intent.
CREATE FUNCTION ldc_comms_api.retire_failed_publication(p_intent uuid) RETURNS void
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    v_approval uuid;
BEGIN
    SELECT a.announcement_schedule_approval_id INTO v_approval
    FROM ldc_ops.transactional_outbox o
    JOIN ldc_comms.announcement_schedule_approval a ON a.announcement_schedule_approval_id::text = o.effect_ref
    JOIN ldc_comms.announcement_edition e USING (announcement_edition_id)
    WHERE o.intent_id = p_intent AND o.producer_module = 'communications'
      AND o.event_kind = 'announcement.publish.synthetic.v1'
    FOR UPDATE OF e;
    IF NOT FOUND THEN RETURN; END IF;
    UPDATE ldc_comms.announcement_schedule_approval SET invalidated_at = clock_timestamp()
    WHERE announcement_schedule_approval_id = v_approval AND invalidated_at IS NULL;
    UPDATE ldc_ops.transactional_outbox SET state = 'failed' WHERE intent_id = p_intent AND state <> 'failed';
END;
$$;
CREATE FUNCTION ldc_comms_api.on_publication_failure() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    PERFORM ldc_comms_api.retire_failed_publication(NEW.intent_id);
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION ldc_comms_api.retire_failed_publication(uuid), ldc_comms_api.on_publication_failure() FROM PUBLIC;
RESET ROLE;
CREATE TRIGGER retire_failed_publication AFTER UPDATE OF state ON ldc_ops.background_job
FOR EACH ROW WHEN (OLD.state IS DISTINCT FROM NEW.state AND NEW.state = 'failed'
                   AND NEW.work_kind = 'announcement.publish.synthetic.v1')
EXECUTE FUNCTION ldc_comms_api.on_publication_failure();
SET LOCAL ROLE ldc_comms_owner;
SELECT ldc_comms_api.retire_failed_publication(intent_id) FROM ldc_ops.background_job
WHERE work_kind = 'announcement.publish.synthetic.v1' AND state = 'failed';
RESET ROLE;
