-- Work Package B (041): Seat lifecycle, capacity, durable FIFO waitlist, paid holds, E coordination, expiry, and cancellation.
-- Implements FR-EVT-004..009, BR-EVT-003..005, D028, D029.
SET LOCAL search_path = pg_catalog;

SET LOCAL ROLE ldc_event_owner;

-- Check student/member eligibility against A (Identity) and E (Finance) contracts.
CREATE FUNCTION ldc_event_api.check_student_eligibility(
    p_person_id uuid,
    p_eligibility text
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_account_standing text;
    v_student_id uuid;
    v_verif_standing text;
    v_membership_id uuid;
    v_cov jsonb;
    v_ob uuid;
BEGIN
    SELECT account_standing INTO v_account_standing
    FROM ldc_identity.person WHERE person_id = p_person_id;
    IF NOT FOUND OR v_account_standing IS DISTINCT FROM 'active' THEN
        RETURN jsonb_build_object('eligible', false, 'finding', 'inactive_account');
    END IF;

    SELECT student_identity_id, verification_standing INTO v_student_id, v_verif_standing
    FROM ldc_identity.student_identity
    WHERE person_id = p_person_id
    ORDER BY student_identity_id LIMIT 1;

    IF v_student_id IS NULL OR v_verif_standing IS DISTINCT FROM 'verified' THEN
        RETURN jsonb_build_object('eligible', false, 'finding', 'not_verified_student');
    END IF;

    IF p_eligibility = 'verified_student' THEN
        RETURN jsonb_build_object(
            'eligible', true,
            'finding', 'eligible',
            'student_identity_id', v_student_id,
            'annual_membership_id', NULL
        );
    END IF;

    SELECT am.annual_membership_id INTO v_membership_id
    FROM ldc_identity.annual_membership am
    JOIN ldc_identity.membership_identity mi ON mi.membership_identity_id = am.membership_identity_id
    WHERE mi.student_identity_id = v_student_id
      AND am.membership_standing = 'active'
    ORDER BY am.annual_membership_id DESC
    LIMIT 1;

    IF v_membership_id IS NULL THEN
        RETURN jsonb_build_object('eligible', false, 'finding', 'membership_required', 'student_identity_id', v_student_id);
    END IF;

    IF p_eligibility = 'active_member_dues_satisfied' THEN
        v_cov := ldc_finance_api.coverage(jsonb_build_object(
            'source_kind', 'annual_dues',
            'source_id', v_membership_id,
            'person_id', p_person_id
        ));
        IF v_cov->>'status' = 'unavailable' THEN
            RETURN jsonb_build_object('eligible', false, 'finding', 'dependency_unavailable', 'student_identity_id', v_student_id, 'annual_membership_id', v_membership_id);
        ELSIF v_cov->>'status' IS DISTINCT FROM 'satisfied' THEN
            RETURN jsonb_build_object('eligible', false, 'finding', 'dues_unpaid', 'student_identity_id', v_student_id, 'annual_membership_id', v_membership_id);
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'eligible', true,
        'finding', 'eligible',
        'student_identity_id', v_student_id,
        'annual_membership_id', v_membership_id
    );
END;
$$;

-- Promote eligible waitlisted students in strict FIFO order (arrival_order, joined_at, waitlist_entry_id).
-- Temporary-skip preserves queue rank (D029).
CREATE FUNCTION ldc_event_api.promote_waitlist_internal(
    p_event_id uuid,
    p_now timestamptz,
    p_correlation uuid,
    p_actor_person_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_pub record;
    v_reserved bigint;
    v_promoted integer := 0;
    v_entry record;
    v_elig jsonb;
    v_due timestamptz;
    v_res_id uuid;
    v_ticket_id uuid;
    v_assess jsonb;
    v_assess_actor uuid;
BEGIN
    SELECT e.publication_standing, es.event_schedule_id, es.registration_closes,
           es.latest_admissible_payment, es.promotion_window,
           ap.admission_policy_id, ap.eligibility, ap.capacity_mode, ap.seat_limit, ap.price
    INTO v_pub
    FROM ldc_event.event e
    JOIN ldc_event.event_publication pub ON pub.event_publication_id = (
        SELECT p2.event_publication_id FROM ldc_event.event_publication p2
        JOIN ldc_event.event_schedule s2 ON s2.event_schedule_id = p2.event_schedule_id
        WHERE s2.event_id = e.event_id AND p2.superseded_at IS NULL
        ORDER BY p2.released_at DESC LIMIT 1
    )
    JOIN ldc_event.event_schedule es ON es.event_schedule_id = pub.event_schedule_id
    JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = pub.admission_policy_id
    WHERE e.event_id = p_event_id;

    IF NOT FOUND OR v_pub.publication_standing <> 'published' THEN
        RETURN jsonb_build_object('promoted', 0);
    END IF;

    IF v_pub.capacity_mode = 'finite' THEN
        SELECT count(*)::bigint INTO v_reserved
        FROM ldc_event.seat_reservation sr
        JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
        WHERE er.event_id = p_event_id AND sr.released_at IS NULL;
        IF v_reserved >= v_pub.seat_limit THEN
            RETURN jsonb_build_object('promoted', 0);
        END IF;
    END IF;

    FOR v_entry IN
        SELECT w.waitlist_entry_id, w.event_registration_id, er.student_identity_id, si.person_id
        FROM ldc_event.waitlist_entry w
        JOIN ldc_event.event_registration er ON er.event_registration_id = w.event_registration_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE er.event_id = p_event_id
          AND w.queue_standing = 'waiting'
          AND er.cancelled_at IS NULL
        ORDER BY w.arrival_order ASC, w.joined_at ASC, w.waitlist_entry_id ASC
    LOOP
        IF v_pub.capacity_mode = 'finite' AND v_reserved >= v_pub.seat_limit THEN
            EXIT;
        END IF;

        v_elig := ldc_event_api.check_student_eligibility(v_entry.person_id, v_pub.eligibility);
        IF NOT COALESCE((v_elig->>'eligible')::boolean, false) THEN
            -- Temporary-skip: record last finding without forfeiting arrival_order (D029).
            UPDATE ldc_event.waitlist_entry
            SET last_eligibility_finding = v_elig->>'finding'
            WHERE waitlist_entry_id = v_entry.waitlist_entry_id;
            CONTINUE;
        END IF;

        IF v_pub.price > 0::ldc_shared.money_dzd THEN
            v_due := NULL;
            IF v_pub.promotion_window IS NOT NULL AND v_pub.promotion_window > 0 THEN
                v_due := p_now + (v_pub.promotion_window * interval '1 second');
            END IF;
            IF v_pub.latest_admissible_payment IS NOT NULL THEN
                v_due := LEAST(COALESCE(v_due, v_pub.latest_admissible_payment), v_pub.latest_admissible_payment);
            END IF;
            IF v_due IS NULL THEN
                v_due := v_pub.registration_closes;
            END IF;
            IF v_due <= p_now THEN
                -- Cutoff reached; cannot promote into paid hold.
                CONTINUE;
            END IF;
        END IF;

        UPDATE ldc_event.waitlist_entry
        SET queue_standing = 'promoted',
            promoted_at = p_now,
            last_eligibility_finding = 'eligible'
        WHERE waitlist_entry_id = v_entry.waitlist_entry_id;

        v_res_id := gen_random_uuid();
        INSERT INTO ldc_event.seat_reservation (
            seat_reservation_id, allocated_at, quoted_amount, payment_due,
            event_registration_id, promoted_waitlist_entry_id
        ) VALUES (
            v_res_id, p_now, v_pub.price,
            CASE WHEN v_pub.price > 0::ldc_shared.money_dzd THEN v_due ELSE NULL END,
            v_entry.event_registration_id, v_entry.waitlist_entry_id
        );

        IF v_pub.price = 0::ldc_shared.money_dzd THEN
            UPDATE ldc_event.event_registration
            SET registration_standing = 'confirmed',
                confirmed_at = p_now,
                eligibility_finding = 'eligible'
            WHERE event_registration_id = v_entry.event_registration_id;

            v_ticket_id := gen_random_uuid();
            INSERT INTO ldc_event.ticket (
                ticket_id, issued_at, event_registration_id, credential_reference
            ) VALUES (
                v_ticket_id, p_now, v_entry.event_registration_id,
                'TKT-' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')
            );
            PERFORM ldc_event_api.emit_outbox('registration.confirmed', v_entry.event_registration_id, p_correlation, p_now);
        ELSE
            UPDATE ldc_event.event_registration
            SET registration_standing = 'held',
                eligibility_finding = 'eligible'
            WHERE event_registration_id = v_entry.event_registration_id;

            v_assess_actor := COALESCE(p_actor_person_id, v_entry.person_id);
            v_assess := ldc_finance_api.assess(
                v_assess_actor,
                jsonb_build_object(
                    'source_kind', 'event',
                    'source_id', v_entry.event_registration_id,
                    'person_id', v_entry.person_id,
                    'quoted_amount', v_pub.price::text
                ),
                p_correlation
            );
            IF v_assess ? 'error' THEN
                RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'finance_assess_failed:' || (v_assess->>'error');
            END IF;
        END IF;

        v_reserved := v_reserved + 1;
        v_promoted := v_promoted + 1;
    END LOOP;

    RETURN jsonb_build_object('promoted', v_promoted);
END;
$$;

-- Expire unpaid reservations at or past payment_due (equality at cutoff expires per D029),
-- open single Finance refund review if partial funds exist, and promote FIFO waitlist.
CREATE FUNCTION ldc_event_api.expire_due_reservations(
    p_at timestamptz DEFAULT clock_timestamp(),
    p_correlation uuid DEFAULT gen_random_uuid(),
    p_actor_person_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_row record;
    v_expired integer := 0;
    v_promoted integer := 0;
    v_ob_id uuid;
    v_has_alloc boolean;
    v_rev jsonb;
    v_promo jsonb;
    v_events uuid[] := ARRAY[]::uuid[];
    v_ev uuid;
    v_system_actor uuid;
BEGIN
    FOR v_row IN
        SELECT sr.seat_reservation_id, sr.event_registration_id, sr.payment_due,
               er.event_id, si.person_id AS debtor_person_id
        FROM ldc_event.seat_reservation sr
        JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE sr.released_at IS NULL
          AND sr.payment_due IS NOT NULL
          AND sr.payment_due <= p_at
        ORDER BY er.event_id, sr.seat_reservation_id
    LOOP
        PERFORM pg_advisory_xact_lock(1401, hashtext(v_row.event_id::text));

        -- Re-check inside lock
        IF NOT EXISTS (
            SELECT 1 FROM ldc_event.seat_reservation sr2
            WHERE sr2.seat_reservation_id = v_row.seat_reservation_id
              AND sr2.released_at IS NULL
              AND sr2.payment_due <= p_at
        ) THEN
            CONTINUE;
        END IF;

        UPDATE ldc_event.seat_reservation
        SET released_at = p_at,
            release_basis = 'expired'
        WHERE seat_reservation_id = v_row.seat_reservation_id;

        UPDATE ldc_event.event_registration
        SET registration_standing = 'expired'
        WHERE event_registration_id = v_row.event_registration_id
          AND registration_standing = 'held';

        UPDATE ldc_event.ticket
        SET invalidated_at = p_at
        WHERE event_registration_id = v_row.event_registration_id
          AND invalidated_at IS NULL;

        SELECT fo.financial_obligation_id INTO v_ob_id
        FROM ldc_finance.financial_obligation fo
        WHERE fo.event_registration_id = v_row.event_registration_id;

        IF v_ob_id IS NOT NULL THEN
            SELECT EXISTS (
                SELECT 1 FROM ldc_finance.payment_allocation pa
                WHERE pa.obligation_id = v_ob_id AND pa.allocation_standing = 'effective'
            ) INTO v_has_alloc;
            IF v_has_alloc THEN
                v_system_actor := COALESCE(
                    p_actor_person_id,
                    (SELECT p.person_id FROM ldc_identity.person p WHERE p.person_id <> v_row.debtor_person_id ORDER BY p.person_id LIMIT 1)
                );
                IF v_system_actor IS NOT NULL AND v_system_actor <> v_row.debtor_person_id THEN
                    v_rev := ldc_finance_api.open_refund_review(
                        v_system_actor,
                        jsonb_build_object(
                            'idempotency_key', v_row.seat_reservation_id::text,
                            'obligation_id', v_ob_id,
                            'cause', 'expiry',
                            'basis', 'Paid reservation expired at cutoff',
                            'expired_reservation_id', v_row.seat_reservation_id
                        ),
                        p_correlation
                    );
                END IF;
            END IF;
        END IF;

        PERFORM ldc_event_api.emit_outbox('reservation.expired', v_row.event_registration_id, p_correlation, p_at);
        v_expired := v_expired + 1;
        IF NOT (v_row.event_id = ANY(v_events)) THEN
            v_events := array_append(v_events, v_row.event_id);
        END IF;
    END LOOP;

    FOREACH v_ev IN ARRAY v_events LOOP
        PERFORM pg_advisory_xact_lock(1401, hashtext(v_ev::text));
        v_promo := ldc_event_api.promote_waitlist_internal(v_ev, p_at, p_correlation, p_actor_person_id);
        v_promoted := v_promoted + COALESCE((v_promo->>'promoted')::integer, 0);
    END LOOP;

    RETURN jsonb_build_object('expired', v_expired, 'promoted', v_promoted);
END;
$$;

-- Student registration, confirmation, cancellation, and whole-event cancellation.
CREATE FUNCTION ldc_event_api.registration_command(
    p_identity jsonb,
    p_operation text,
    p_body jsonb,
    p_correlation uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person_id uuid;
    v_hist_actor uuid;
    v_now timestamptz := COALESCE((p_body->>'as_of')::timestamptz, clock_timestamp());
    v_event_id uuid;
    v_reg_id uuid;
    v_res_id uuid;
    v_ticket_id uuid;
    v_wait_id uuid;
    v_pub record;
    v_elig jsonb;
    v_reserved bigint;
    v_has_waiting boolean;
    v_arrival bigint;
    v_due timestamptz;
    v_assess jsonb;
    v_cov jsonb;
    v_reg record;
    v_sr record;
    v_ob_id uuid;
    v_has_alloc boolean;
    v_rev jsonb;
    v_promo jsonb;
    v_reason text;
    v_other_actor uuid;
    v_cred text;
BEGIN
    v_actor := ldc_event_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_event_api.parse_uuid(v_actor->>'person_id');
    v_hist_actor := ldc_event_api.ensure_historical_actor(v_person_id);

    IF p_operation = 'events.register' THEN
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        IF v_event_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

        PERFORM pg_advisory_xact_lock(1401, hashtext(v_event_id::text));
        -- Expire any due holds first so capacity is accurate.
        PERFORM ldc_event_api.expire_due_reservations(v_now, p_correlation, v_person_id);

        SELECT e.publication_standing, pub.event_publication_id,
               es.event_schedule_id, es.registration_opens, es.registration_closes,
               es.latest_admissible_payment, es.promotion_window,
               ap.admission_policy_id, ap.eligibility, ap.capacity_mode, ap.seat_limit,
               ap.waiting_enabled, ap.price, ap.reentry_permitted
        INTO v_pub
        FROM ldc_event.event e
        JOIN ldc_event.event_publication pub ON pub.event_publication_id = (
            SELECT p2.event_publication_id FROM ldc_event.event_publication p2
            JOIN ldc_event.event_schedule s2 ON s2.event_schedule_id = p2.event_schedule_id
            WHERE s2.event_id = e.event_id AND p2.superseded_at IS NULL
            ORDER BY p2.released_at DESC LIMIT 1
        )
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = pub.event_schedule_id
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = pub.admission_policy_id
        WHERE e.event_id = v_event_id;

        IF NOT FOUND OR v_pub.publication_standing <> 'published' THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;

        IF (v_pub.registration_opens IS NOT NULL AND v_now < v_pub.registration_opens)
           OR v_now >= v_pub.registration_closes THEN
            RETURN '{"error":"registration_closed"}'::jsonb;
        END IF;

        v_elig := ldc_event_api.check_student_eligibility(v_person_id, v_pub.eligibility);
        IF (v_elig->>'finding') = 'dependency_unavailable' THEN
            RETURN '{"error":"dependency_unavailable"}'::jsonb;
        ELSIF NOT COALESCE((v_elig->>'eligible')::boolean, false) THEN
            RETURN jsonb_build_object('error', 'forbidden', 'reason', v_elig->>'finding');
        END IF;

        -- Prevent duplicate live allocation across bookings and queue.
        IF EXISTS (
            SELECT 1 FROM ldc_event.event_registration er
            WHERE er.event_id = v_event_id
              AND er.student_identity_id = (v_elig->>'student_identity_id')::uuid
              AND er.registration_standing IN ('confirmed', 'held', 'waitlisted')
              AND er.cancelled_at IS NULL
        ) THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        IF NOT v_pub.reentry_permitted AND EXISTS (
            SELECT 1 FROM ldc_event.event_registration er
            WHERE er.event_id = v_event_id
              AND er.student_identity_id = (v_elig->>'student_identity_id')::uuid
              AND er.cancelled_at IS NOT NULL
        ) THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        SELECT count(*)::bigint INTO v_reserved
        FROM ldc_event.seat_reservation sr
        JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
        WHERE er.event_id = v_event_id AND sr.released_at IS NULL;

        SELECT EXISTS (
            SELECT 1 FROM ldc_event.waitlist_entry w
            JOIN ldc_event.event_registration er ON er.event_registration_id = w.event_registration_id
            WHERE er.event_id = v_event_id AND w.queue_standing = 'waiting'
        ) INTO v_has_waiting;

        v_reg_id := gen_random_uuid();

        -- Finite capacity: must queue if full or if waiting entries exist (no newcomer leapfrog).
        IF v_pub.capacity_mode = 'finite' AND (v_reserved >= v_pub.seat_limit OR v_has_waiting) THEN
            IF NOT v_pub.waiting_enabled THEN
                RETURN '{"error":"capacity_full"}'::jsonb;
            END IF;

            SELECT COALESCE(max(w.arrival_order), 0) + 1 INTO v_arrival
            FROM ldc_event.waitlist_entry w
            JOIN ldc_event.event_registration er ON er.event_registration_id = w.event_registration_id
            WHERE er.event_id = v_event_id;

            INSERT INTO ldc_event.event_registration (
                event_registration_id, requested_at, registration_standing, eligibility_finding,
                event_id, admission_policy_id, event_schedule_id, student_identity_id, annual_membership_id
            ) VALUES (
                v_reg_id, v_now, 'waitlisted', 'eligible',
                v_event_id, v_pub.admission_policy_id, v_pub.event_schedule_id,
                (v_elig->>'student_identity_id')::uuid,
                ldc_event_api.parse_uuid(v_elig->>'annual_membership_id')
            );

            v_wait_id := gen_random_uuid();
            INSERT INTO ldc_event.waitlist_entry (
                waitlist_entry_id, joined_at, arrival_order, queue_standing,
                last_eligibility_finding, event_registration_id
            ) VALUES (
                v_wait_id, v_now, v_arrival, 'waiting', 'eligible', v_reg_id
            );

            PERFORM ldc_service.write_audit(v_person_id, 'events.registration.waitlisted', 'event_registration', v_reg_id, p_correlation, 'waitlisted', 'authorized');
            RETURN jsonb_build_object(
                'registration_id', v_reg_id,
                'event_id', v_event_id,
                'standing', 'waitlisted',
                'waitlist_position', v_arrival,
                'payment_due', NULL
            );
        END IF;

        -- Seat available! Free vs Paid.
        IF v_pub.price = 0::ldc_shared.money_dzd THEN
            INSERT INTO ldc_event.event_registration (
                event_registration_id, requested_at, registration_standing, eligibility_finding,
                confirmed_at, event_id, admission_policy_id, event_schedule_id,
                student_identity_id, annual_membership_id
            ) VALUES (
                v_reg_id, v_now, 'confirmed', 'eligible',
                v_now, v_event_id, v_pub.admission_policy_id, v_pub.event_schedule_id,
                (v_elig->>'student_identity_id')::uuid,
                ldc_event_api.parse_uuid(v_elig->>'annual_membership_id')
            );

            v_res_id := gen_random_uuid();
            INSERT INTO ldc_event.seat_reservation (
                seat_reservation_id, allocated_at, quoted_amount, event_registration_id
            ) VALUES (
                v_res_id, v_now, 0, v_reg_id
            );

            v_ticket_id := gen_random_uuid();
            v_cred := 'TKT-' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
            INSERT INTO ldc_event.ticket (
                ticket_id, issued_at, event_registration_id, credential_reference
            ) VALUES (
                v_ticket_id, v_now, v_reg_id, v_cred
            );

            PERFORM ldc_service.write_audit(v_person_id, 'events.registration.confirmed', 'event_registration', v_reg_id, p_correlation, 'free_confirmed', 'authorized');
            PERFORM ldc_event_api.emit_outbox('registration.confirmed', v_reg_id, p_correlation, v_now);

            RETURN jsonb_build_object(
                'registration_id', v_reg_id,
                'event_id', v_event_id,
                'standing', 'confirmed',
                'ticket_id', v_ticket_id,
                'payment_due', NULL
            );
        ELSE
            v_due := NULL;
            IF v_pub.promotion_window IS NOT NULL AND v_pub.promotion_window > 0 THEN
                v_due := v_now + (v_pub.promotion_window * interval '1 second');
            END IF;
            IF v_pub.latest_admissible_payment IS NOT NULL THEN
                v_due := LEAST(COALESCE(v_due, v_pub.latest_admissible_payment), v_pub.latest_admissible_payment);
            END IF;
            IF v_due IS NULL THEN
                v_due := v_pub.registration_closes;
            END IF;
            IF v_due <= v_now THEN
                RETURN '{"error":"registration_closed"}'::jsonb;
            END IF;

            INSERT INTO ldc_event.event_registration (
                event_registration_id, requested_at, registration_standing, eligibility_finding,
                event_id, admission_policy_id, event_schedule_id,
                student_identity_id, annual_membership_id
            ) VALUES (
                v_reg_id, v_now, 'held', 'eligible',
                v_event_id, v_pub.admission_policy_id, v_pub.event_schedule_id,
                (v_elig->>'student_identity_id')::uuid,
                ldc_event_api.parse_uuid(v_elig->>'annual_membership_id')
            );

            v_res_id := gen_random_uuid();
            INSERT INTO ldc_event.seat_reservation (
                seat_reservation_id, allocated_at, quoted_amount, payment_due, event_registration_id
            ) VALUES (
                v_res_id, v_now, v_pub.price, v_due, v_reg_id
            );

            v_assess := ldc_finance_api.assess(
                v_person_id,
                jsonb_build_object(
                    'source_kind', 'event',
                    'source_id', v_reg_id,
                    'person_id', v_person_id,
                    'quoted_amount', v_pub.price::text
                ),
                p_correlation
            );
            IF v_assess ? 'error' THEN
                RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'finance_assess_failed:' || (v_assess->>'error');
            END IF;

            PERFORM ldc_service.write_audit(v_person_id, 'events.registration.held', 'event_registration', v_reg_id, p_correlation, v_pub.price::text, 'authorized');
            RETURN jsonb_build_object(
                'registration_id', v_reg_id,
                'event_id', v_event_id,
                'standing', 'held',
                'quoted_amount', v_pub.price::text,
                'obligation_id', v_assess->>'id',
                'payment_due', v_due
            );
        END IF;

    ELSIF p_operation = 'events.confirm_registration' THEN
        v_reg_id := ldc_event_api.parse_uuid(p_body->>'registration_id');
        IF v_reg_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

        SELECT er.*, si.person_id AS owner_person_id, ap.eligibility
        INTO v_reg
        FROM ldc_event.event_registration er
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = er.admission_policy_id
        WHERE er.event_registration_id = v_reg_id;

        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
        IF v_reg.owner_person_id <> v_person_id AND NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;

        PERFORM pg_advisory_xact_lock(1401, hashtext(v_reg.event_id::text));
        PERFORM ldc_event_api.expire_due_reservations(v_now, p_correlation, v_person_id);

        SELECT * INTO v_reg FROM ldc_event.event_registration WHERE event_registration_id = v_reg_id;
        IF v_reg.registration_standing = 'confirmed' THEN
            SELECT ticket_id INTO v_ticket_id FROM ldc_event.ticket WHERE event_registration_id = v_reg_id AND invalidated_at IS NULL LIMIT 1;
            RETURN jsonb_build_object('registration_id', v_reg_id, 'standing', 'confirmed', 'ticket_id', v_ticket_id);
        END IF;
        IF v_reg.registration_standing <> 'held' OR v_reg.cancelled_at IS NOT NULL THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        SELECT * INTO v_sr FROM ldc_event.seat_reservation WHERE event_registration_id = v_reg_id AND released_at IS NULL;
        IF NOT FOUND OR (v_sr.payment_due IS NOT NULL AND v_now >= v_sr.payment_due) THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        v_elig := ldc_event_api.check_student_eligibility(v_person_id, (SELECT eligibility FROM ldc_event.admission_policy WHERE admission_policy_id = v_reg.admission_policy_id));
        IF (v_elig->>'finding') = 'dependency_unavailable' THEN
            RETURN '{"error":"dependency_unavailable"}'::jsonb;
        ELSIF NOT COALESCE((v_elig->>'eligible')::boolean, false) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;

        v_cov := ldc_finance_api.coverage(jsonb_build_object(
            'source_kind', 'event',
            'source_id', v_reg_id,
            'person_id', (SELECT si.person_id FROM ldc_identity.student_identity si WHERE si.student_identity_id = v_reg.student_identity_id)
        ));
        IF v_cov->>'status' = 'unavailable' THEN
            RETURN '{"error":"dependency_unavailable"}'::jsonb;
        ELSIF v_cov->>'status' IS DISTINCT FROM 'satisfied' THEN
            RETURN '{"error":"payment_required"}'::jsonb;
        END IF;

        UPDATE ldc_event.event_registration
        SET registration_standing = 'confirmed',
            confirmed_at = v_now
        WHERE event_registration_id = v_reg_id;

        v_ticket_id := gen_random_uuid();
        v_cred := 'TKT-' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
        INSERT INTO ldc_event.ticket (
            ticket_id, issued_at, event_registration_id, credential_reference
        ) VALUES (
            v_ticket_id, v_now, v_reg_id, v_cred
        );

        PERFORM ldc_service.write_audit(v_person_id, 'events.registration.confirmed', 'event_registration', v_reg_id, p_correlation, 'paid_confirmed', 'authorized');
        PERFORM ldc_event_api.emit_outbox('registration.confirmed', v_reg_id, p_correlation, v_now);

        RETURN jsonb_build_object(
            'registration_id', v_reg_id,
            'event_id', v_reg.event_id,
            'standing', 'confirmed',
            'ticket_id', v_ticket_id
        );

    ELSIF p_operation = 'events.cancel_registration' THEN
        v_reg_id := ldc_event_api.parse_uuid(p_body->>'registration_id');
        v_reason := NULLIF(btrim(p_body->>'reason'), '');
        IF v_reg_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

        SELECT er.*, si.person_id AS owner_person_id, es.cancellation_cutoff
        INTO v_reg
        FROM ldc_event.event_registration er
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = er.event_schedule_id
        WHERE er.event_registration_id = v_reg_id;

        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
        IF v_reg.owner_person_id <> v_person_id THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;

        PERFORM pg_advisory_xact_lock(1401, hashtext(v_reg.event_id::text));

        SELECT * INTO v_reg FROM ldc_event.event_registration WHERE event_registration_id = v_reg_id;
        IF v_reg.registration_standing NOT IN ('confirmed', 'held', 'waitlisted') OR v_reg.cancelled_at IS NOT NULL THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        IF v_reg.registration_standing IN ('confirmed', 'held') AND v_now >= (
            SELECT es.cancellation_cutoff FROM ldc_event.event_schedule es WHERE es.event_schedule_id = v_reg.event_schedule_id
        ) THEN
            RETURN '{"error":"cancellation_cutoff_passed"}'::jsonb;
        END IF;

        UPDATE ldc_event.event_registration
        SET registration_standing = 'cancelled',
            cancelled_at = v_now,
            cancellation_basis = COALESCE(v_reason, 'participant_cancelled'),
            cancellation_actor_id = v_hist_actor
        WHERE event_registration_id = v_reg_id;

        UPDATE ldc_event.seat_reservation
        SET released_at = v_now,
            release_basis = 'participant_cancelled'
        WHERE event_registration_id = v_reg_id AND released_at IS NULL;

        UPDATE ldc_event.waitlist_entry
        SET queue_standing = 'left',
            left_at = v_now
        WHERE event_registration_id = v_reg_id AND queue_standing = 'waiting';

        UPDATE ldc_event.ticket
        SET invalidated_at = v_now
        WHERE event_registration_id = v_reg_id AND invalidated_at IS NULL;

        -- Open refund review if paid allocations exist (using non-debtor actor if available).
        SELECT fo.financial_obligation_id INTO v_ob_id
        FROM ldc_finance.financial_obligation fo WHERE fo.event_registration_id = v_reg_id;
        IF v_ob_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM ldc_finance.payment_allocation pa WHERE pa.obligation_id = v_ob_id AND pa.allocation_standing = 'effective'
        ) THEN
            SELECT p.person_id INTO v_other_actor FROM ldc_identity.person p WHERE p.person_id <> v_person_id ORDER BY p.person_id LIMIT 1;
            IF v_other_actor IS NOT NULL THEN
                v_rev := ldc_finance_api.open_refund_review(
                    v_other_actor,
                    jsonb_build_object(
                        'idempotency_key', v_reg_id::text,
                        'obligation_id', v_ob_id,
                        'cause', 'cancellation',
                        'basis', COALESCE(v_reason, 'Participant cancelled before cutoff')
                    ),
                    p_correlation
                );
            END IF;
        END IF;

        v_promo := ldc_event_api.promote_waitlist_internal(v_reg.event_id, v_now, p_correlation, v_person_id);
        PERFORM ldc_service.write_audit(v_person_id, 'events.registration.cancelled', 'event_registration', v_reg_id, p_correlation, 'participant_cancelled', 'authorized');

        RETURN jsonb_build_object(
            'registration_id', v_reg_id,
            'event_id', v_reg.event_id,
            'standing', 'cancelled',
            'promoted', COALESCE((v_promo->>'promoted')::integer, 0)
        );

    ELSIF p_operation = 'events.cancel_event' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.cancel') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        v_reason := NULLIF(btrim(p_body->>'reason'), '');
        IF v_event_id IS NULL OR v_reason IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

        PERFORM pg_advisory_xact_lock(1401, hashtext(v_event_id::text));

        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event_id AND publication_standing <> 'cancelled') THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;

        UPDATE ldc_event.event
        SET publication_standing = 'cancelled',
            cancelled_at = v_now,
            cancellation_reason = v_reason,
            cancellation_actor_id = v_hist_actor
        WHERE event_id = v_event_id;

        UPDATE ldc_event.seat_reservation sr
        SET released_at = v_now,
            release_basis = 'event_cancelled'
        FROM ldc_event.event_registration er
        WHERE sr.event_registration_id = er.event_registration_id
          AND er.event_id = v_event_id
          AND sr.released_at IS NULL;

        UPDATE ldc_event.waitlist_entry w
        SET queue_standing = 'cancelled',
            left_at = v_now
        FROM ldc_event.event_registration er
        WHERE w.event_registration_id = er.event_registration_id
          AND er.event_id = v_event_id
          AND w.queue_standing = 'waiting';

        UPDATE ldc_event.ticket t
        SET invalidated_at = v_now
        FROM ldc_event.event_registration er
        WHERE t.event_registration_id = er.event_registration_id
          AND er.event_id = v_event_id
          AND t.invalidated_at IS NULL;

        FOR v_reg IN
            SELECT er.event_registration_id, si.person_id AS debtor_person_id, fo.financial_obligation_id
            FROM ldc_event.event_registration er
            JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
            LEFT JOIN ldc_finance.financial_obligation fo ON fo.event_registration_id = er.event_registration_id
            WHERE er.event_id = v_event_id
              AND er.registration_standing IN ('confirmed', 'held', 'waitlisted')
              AND er.cancelled_at IS NULL
        LOOP
            UPDATE ldc_event.event_registration
            SET registration_standing = 'cancelled',
                cancelled_at = v_now,
                cancellation_basis = 'event_cancelled',
                cancellation_actor_id = v_hist_actor
            WHERE event_registration_id = v_reg.event_registration_id;

            IF v_reg.financial_obligation_id IS NOT NULL AND EXISTS (
                SELECT 1 FROM ldc_finance.payment_allocation pa
                WHERE pa.obligation_id = v_reg.financial_obligation_id AND pa.allocation_standing = 'effective'
            ) THEN
                v_other_actor := v_person_id;
                IF v_other_actor = v_reg.debtor_person_id THEN
                    SELECT p.person_id INTO v_other_actor FROM ldc_identity.person p WHERE p.person_id <> v_reg.debtor_person_id ORDER BY p.person_id LIMIT 1;
                END IF;
                IF v_other_actor IS NOT NULL THEN
                    PERFORM ldc_finance_api.open_refund_review(
                        v_other_actor,
                        jsonb_build_object(
                            'idempotency_key', v_reg.event_registration_id::text,
                            'obligation_id', v_reg.financial_obligation_id,
                            'cause', 'cancellation',
                            'basis', 'Whole event cancelled: ' || v_reason
                        ),
                        p_correlation
                    );
                END IF;
            END IF;
        END LOOP;

        PERFORM ldc_service.write_audit(v_person_id, 'events.event.cancelled', 'event', v_event_id, p_correlation, v_reason, 'authorized');
        RETURN jsonb_build_object('event_id', v_event_id, 'standing', 'cancelled', 'cancelled_at', v_now);
    END IF;

    RETURN '{"error":"invalid_input"}'::jsonb;
END;
$$;

CREATE FUNCTION ldc_event_api.my_registrations(p_identity jsonb, p_language text DEFAULT 'en') RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb := ldc_event_api.resolve_verified_actor(p_identity, 'events.my_registrations');
    v_person_id uuid := ldc_event_api.parse_uuid(v_actor->>'person_id');
BEGIN
    RETURN (
        SELECT jsonb_build_object(
            'items', COALESCE(jsonb_agg(jsonb_build_object(
                'registration_id', er.event_registration_id,
                'event_id', er.event_id,
                'standing', er.registration_standing,
                'requested_at', er.requested_at,
                'confirmed_at', er.confirmed_at,
                'cancelled_at', er.cancelled_at,
                'event_title', COALESCE(w->>'title', 'Event'),
                'language', COALESCE(w->>'language', 'en'),
                'direction', COALESCE(w->>'direction', 'ltr'),
                'start', es.start,
                'finish', es.finish,
                'location', es.location,
                'cancellation_cutoff', es.cancellation_cutoff,
                'quoted_amount', sr.quoted_amount::text,
                'payment_due', sr.payment_due,
                'waitlist_position', we.arrival_order,
                'waitlist_standing', we.queue_standing,
                'ticket_id', t.ticket_id,
                'certificate_enabled', ap.certificate_enabled
            ) ORDER BY er.requested_at DESC, er.event_registration_id DESC), '[]'::jsonb)
        )
        FROM ldc_event.event_registration er
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = er.event_schedule_id
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = er.admission_policy_id
        LEFT JOIN ldc_event.seat_reservation sr ON sr.event_registration_id = er.event_registration_id
        LEFT JOIN ldc_event.waitlist_entry we ON we.event_registration_id = er.event_registration_id
        LEFT JOIN ldc_event.ticket t ON t.event_registration_id = er.event_registration_id AND t.invalidated_at IS NULL
        CROSS JOIN LATERAL (SELECT ldc_event_api.pick_draft_wording(er.event_id, COALESCE(p_language, 'en')) AS w) wd
        WHERE si.person_id = v_person_id
    );
END;
$$;

CREATE FUNCTION ldc_event_api.my_ticket(p_identity jsonb, p_registration_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb := ldc_event_api.resolve_verified_actor(p_identity, 'events.my_ticket');
    v_person_id uuid := ldc_event_api.parse_uuid(v_actor->>'person_id');
    v_res jsonb;
BEGIN
    SELECT jsonb_build_object(
        'ticket_id', t.ticket_id,
        'registration_id', er.event_registration_id,
        'event_id', er.event_id,
        'credential_reference', t.credential_reference,
        'issued_at', t.issued_at,
        'invalidated_at', t.invalidated_at,
        'redeemed_at', t.redeemed_at,
        'valid', (t.invalidated_at IS NULL AND t.redeemed_at IS NULL AND er.registration_standing = 'confirmed')
    ) INTO v_res
    FROM ldc_event.ticket t
    JOIN ldc_event.event_registration er ON er.event_registration_id = t.event_registration_id
    JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
    WHERE er.event_registration_id = p_registration_id
      AND si.person_id = v_person_id
    ORDER BY t.issued_at DESC
    LIMIT 1;

    IF v_res IS NULL THEN
        RETURN '{"error":"not_found"}'::jsonb;
    END IF;
    RETURN v_res;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_event_api.registration_command(jsonb, text, jsonb, uuid),
    ldc_event_api.my_registrations(jsonb, text),
    ldc_event_api.my_ticket(jsonb, uuid),
    ldc_event_api.expire_due_reservations(timestamptz, uuid, uuid)
TO ldc_app_runtime;

GRANT EXECUTE ON FUNCTION
    ldc_event_api.expire_due_reservations(timestamptz, uuid, uuid)
TO ldc_worker_runtime;

RESET ROLE;
