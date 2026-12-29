-- Work Package B (042): Attendance (QR & manual), corrections, detached feedback, and certificates.
-- Implements FR-EVT-010..013, BR-EVT-006, D030, D040.
SET LOCAL search_path = pg_catalog;

SET LOCAL ROLE ldc_event_owner;

-- Effective attendance finding = latest correction if any, else original_finding.
CREATE FUNCTION ldc_event_api.effective_attendance_finding(p_attendance_id uuid) RETURNS text
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT COALESCE(
        (SELECT ac.revised_finding FROM ldc_event.attendance_correction ac
         WHERE ac.attendance_record_id = p_attendance_id
         ORDER BY ac.recorded_at DESC, ac.attendance_correction_id DESC LIMIT 1),
        (SELECT ar.original_finding FROM ldc_event.attendance_record ar
         WHERE ar.attendance_record_id = p_attendance_id)
    )
$$;

-- Scoped attendee roster for assigned attendance authority.
CREATE FUNCTION ldc_event_api.event_attendees(p_identity jsonb, p_event_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb := ldc_event_api.resolve_verified_actor(p_identity, 'events.attendees');
BEGIN
    IF NOT (
        ldc_event_api.has_permission(v_actor, 'events.attendance')
        OR ldc_event_api.has_permission(v_actor, 'events.author')
        OR ldc_event_api.is_president(v_actor)
    ) THEN
        RETURN '{"error":"forbidden"}'::jsonb;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = p_event_id) THEN
        RETURN '{"error":"not_found"}'::jsonb;
    END IF;

    RETURN (
        SELECT jsonb_build_object(
            'event_id', p_event_id,
            'items', COALESCE(jsonb_agg(jsonb_build_object(
                'registration_id', er.event_registration_id,
                'student_identity_id', er.student_identity_id,
                'person_id', si.person_id,
                'standing', er.registration_standing,
                'requested_at', er.requested_at,
                'confirmed_at', er.confirmed_at,
                'waitlist_position', we.arrival_order,
                'attendance_id', ar.attendance_record_id,
                'attendance_method', ar.method,
                'attendance_finding', COALESCE(
                    (SELECT ac.revised_finding FROM ldc_event.attendance_correction ac
                     WHERE ac.attendance_record_id = ar.attendance_record_id
                     ORDER BY ac.recorded_at DESC, ac.attendance_correction_id DESC LIMIT 1),
                    ar.original_finding
                ),
                'observed_at', ar.observed_at
            ) ORDER BY er.requested_at ASC, er.event_registration_id ASC), '[]'::jsonb)
        )
        FROM ldc_event.event_registration er
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        LEFT JOIN ldc_event.waitlist_entry we ON we.event_registration_id = er.event_registration_id
        LEFT JOIN ldc_event.attendance_record ar ON ar.event_registration_id = er.event_registration_id
        WHERE er.event_id = p_event_id
    );
END;
$$;

CREATE FUNCTION ldc_event_api.my_certificate(p_identity jsonb, p_registration_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb := ldc_event_api.resolve_verified_actor(p_identity, 'events.my_certificate');
    v_person_id uuid := ldc_event_api.parse_uuid(v_actor->>'person_id');
    v_reg record;
    v_cert record;
    v_finding text;
BEGIN
    SELECT er.event_registration_id, er.event_id, si.person_id, ap.certificate_enabled,
           ar.attendance_record_id
    INTO v_reg
    FROM ldc_event.event_registration er
    JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
    JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = er.admission_policy_id
    LEFT JOIN ldc_event.attendance_record ar ON ar.event_registration_id = er.event_registration_id
    WHERE er.event_registration_id = p_registration_id;

    IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
    IF v_reg.person_id <> v_person_id THEN RETURN '{"error":"forbidden"}'::jsonb; END IF;

    IF NOT v_reg.certificate_enabled THEN
        RETURN jsonb_build_object(
            'registration_id', p_registration_id,
            'eligible', false,
            'standing', 'not_applicable'
        );
    END IF;

    IF v_reg.attendance_record_id IS NULL THEN
        RETURN jsonb_build_object(
            'registration_id', p_registration_id,
            'eligible', false,
            'standing', 'unavailable'
        );
    END IF;

    v_finding := ldc_event_api.effective_attendance_finding(v_reg.attendance_record_id);

    SELECT * INTO v_cert
    FROM ldc_event.event_certificate ec
    WHERE ec.attendance_record_id = v_reg.attendance_record_id
    ORDER BY ec.issued_at DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'registration_id', p_registration_id,
            'eligible', (v_finding = 'present'),
            'standing', CASE WHEN v_finding = 'present' THEN 'pending_issue' ELSE 'unavailable' END
        );
    END IF;

    IF v_cert.issue_standing IN ('suspended', 'revoked') OR v_cert.revoked_at IS NOT NULL OR v_finding <> 'present' THEN
        RETURN jsonb_build_object(
            'certificate_id', v_cert.event_certificate_id,
            'registration_id', p_registration_id,
            'eligible', false,
            'standing', v_cert.issue_standing,
            'revoked_at', v_cert.revoked_at
        );
    END IF;

    RETURN jsonb_build_object(
        'certificate_id', v_cert.event_certificate_id,
        'registration_id', p_registration_id,
        'eligible', true,
        'standing', v_cert.issue_standing,
        'issued_at', v_cert.issued_at,
        'rendition_asset_id', v_cert.rendition_asset_id
    );
END;
$$;

CREATE FUNCTION ldc_event_api.attendance_command(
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
    v_att_id uuid;
    v_corr_id uuid;
    v_cert_id uuid;
    v_method text;
    v_cred text;
    v_manual_reason text;
    v_reason text;
    v_finding text;
    v_ticket record;
    v_reg record;
    v_att record;
    v_cert record;
    v_feedback_id uuid;
    v_rating bigint;
    v_rec boolean;
    v_comment text;
BEGIN
    v_actor := ldc_event_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_event_api.parse_uuid(v_actor->>'person_id');
    v_hist_actor := ldc_event_api.ensure_historical_actor(v_person_id);

    IF p_operation = 'events.record_attendance' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.attendance') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        v_method := p_body->>'method';
        IF v_event_id IS NULL OR v_method NOT IN ('qr', 'manual') THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        PERFORM pg_advisory_xact_lock(1402, hashtext(v_event_id::text));

        IF v_method = 'qr' THEN
            v_cred := NULLIF(btrim(p_body->>'credential_reference'), '');
            IF v_cred IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

            SELECT t.*, er.event_id, er.registration_standing
            INTO v_ticket
            FROM ldc_event.ticket t
            JOIN ldc_event.event_registration er ON er.event_registration_id = t.event_registration_id
            WHERE t.credential_reference = v_cred;

            IF NOT FOUND OR v_ticket.event_id <> v_event_id THEN
                RETURN '{"error":"not_found"}'::jsonb;
            END IF;
            IF v_ticket.invalidated_at IS NOT NULL OR v_ticket.registration_standing <> 'confirmed' THEN
                RETURN '{"error":"conflict"}'::jsonb;
            END IF;
            IF v_ticket.redeemed_at IS NOT NULL THEN
                -- Replay / duplicate check
                SELECT * INTO v_att FROM ldc_event.attendance_record WHERE event_registration_id = v_ticket.event_registration_id;
                IF FOUND THEN
                    RETURN jsonb_build_object(
                        'attendance_id', v_att.attendance_record_id,
                        'registration_id', v_att.event_registration_id,
                        'method', v_att.method,
                        'finding', ldc_event_api.effective_attendance_finding(v_att.attendance_record_id),
                        'duplicate', true
                    );
                END IF;
                RETURN '{"error":"conflict"}'::jsonb;
            END IF;

            v_reg_id := v_ticket.event_registration_id;
            IF EXISTS (SELECT 1 FROM ldc_event.attendance_record WHERE event_registration_id = v_reg_id) THEN
                RETURN '{"error":"conflict"}'::jsonb;
            END IF;

            UPDATE ldc_event.ticket SET redeemed_at = v_now WHERE ticket_id = v_ticket.ticket_id;

            v_att_id := gen_random_uuid();
            INSERT INTO ldc_event.attendance_record (
                attendance_record_id, observed_at, method, original_finding,
                event_registration_id, redeemed_ticket_id, observer_actor_id
            ) VALUES (
                v_att_id, v_now, 'qr', 'present', v_reg_id, v_ticket.ticket_id, v_hist_actor
            );
        ELSE
            v_reg_id := ldc_event_api.parse_uuid(p_body->>'registration_id');
            v_manual_reason := NULLIF(btrim(p_body->>'manual_reason'), '');
            IF v_reg_id IS NULL OR v_manual_reason IS NULL THEN
                RETURN '{"error":"invalid_input"}'::jsonb;
            END IF;

            SELECT * INTO v_reg FROM ldc_event.event_registration
            WHERE event_registration_id = v_reg_id AND event_id = v_event_id;
            IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
            IF v_reg.registration_standing <> 'confirmed' THEN RETURN '{"error":"conflict"}'::jsonb; END IF;

            SELECT * INTO v_att FROM ldc_event.attendance_record WHERE event_registration_id = v_reg_id;
            IF FOUND THEN
                RETURN jsonb_build_object(
                    'attendance_id', v_att.attendance_record_id,
                    'registration_id', v_att.event_registration_id,
                    'method', v_att.method,
                    'finding', ldc_event_api.effective_attendance_finding(v_att.attendance_record_id),
                    'duplicate', true
                );
            END IF;

            v_att_id := gen_random_uuid();
            INSERT INTO ldc_event.attendance_record (
                attendance_record_id, observed_at, method, manual_reason, original_finding,
                event_registration_id, observer_actor_id
            ) VALUES (
                v_att_id, v_now, 'manual', v_manual_reason, 'present', v_reg_id, v_hist_actor
            );
        END IF;

        PERFORM ldc_service.write_audit(v_person_id, 'events.attendance.recorded', 'attendance_record', v_att_id, p_correlation, v_method, 'authorized');
        RETURN jsonb_build_object(
            'attendance_id', v_att_id,
            'registration_id', v_reg_id,
            'method', v_method,
            'finding', 'present',
            'duplicate', false
        );

    ELSIF p_operation = 'events.correct_attendance' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.attendance') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_att_id := ldc_event_api.parse_uuid(p_body->>'attendance_id');
        v_finding := p_body->>'revised_finding';
        v_reason := NULLIF(btrim(p_body->>'reason'), '');
        IF v_att_id IS NULL OR v_reason IS NULL OR v_finding NOT IN ('present', 'absent', 'revoked') THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        SELECT * INTO v_att FROM ldc_event.attendance_record WHERE attendance_record_id = v_att_id;
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;

        v_corr_id := gen_random_uuid();
        INSERT INTO ldc_event.attendance_correction (
            attendance_correction_id, recorded_at, revised_finding, reason, attendance_record_id, correcting_actor_id
        ) VALUES (
            v_corr_id, v_now, v_finding, v_reason, v_att_id, v_hist_actor
        );

        IF v_finding IN ('absent', 'revoked') THEN
            FOR v_cert IN
                SELECT * FROM ldc_event.event_certificate
                WHERE attendance_record_id = v_att_id AND issue_standing = 'active' AND revoked_at IS NULL
            LOOP
                UPDATE ldc_event.event_certificate
                SET issue_standing = 'revoked',
                    revoked_at = v_now
                WHERE event_certificate_id = v_cert.event_certificate_id;

                INSERT INTO ldc_event.certificate_status_event (
                    certificate_status_event_id, event_certificate_id, attendance_correction_id,
                    decider_actor_id, occurred_at, outcome, reason
                ) VALUES (
                    gen_random_uuid(), v_cert.event_certificate_id, v_corr_id,
                    v_hist_actor, v_now, 'revoked', 'Attendance corrected to ' || v_finding || ': ' || v_reason
                );
            END LOOP;
        END IF;

        PERFORM ldc_service.write_audit(v_person_id, 'events.attendance.corrected', 'attendance_correction', v_corr_id, p_correlation, v_finding, 'authorized');
        RETURN jsonb_build_object('correction_id', v_corr_id, 'attendance_id', v_att_id, 'revised_finding', v_finding);

    ELSIF p_operation = 'events.submit_feedback' THEN
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        v_rating := (p_body->>'rating')::bigint;
        v_rec := (p_body->>'recommendation')::boolean;
        v_comment := NULLIF(btrim(p_body->>'comment'), '');
        IF v_event_id IS NULL OR (v_rating IS NOT NULL AND (v_rating < 1 OR v_rating > 5)) THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        SELECT ar.attendance_record_id INTO v_att_id
        FROM ldc_event.attendance_record ar
        JOIN ldc_event.event_registration er ON er.event_registration_id = ar.event_registration_id
        JOIN ldc_identity.student_identity si ON si.student_identity_id = er.student_identity_id
        WHERE er.event_id = v_event_id
          AND si.person_id = v_person_id
          AND er.registration_standing = 'confirmed'
        LIMIT 1;

        IF v_att_id IS NULL OR ldc_event_api.effective_attendance_finding(v_att_id) <> 'present' THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;

        PERFORM pg_advisory_xact_lock(1403, hashtext(v_att_id::text));
        IF EXISTS (SELECT 1 FROM ldc_event.feedback_eligibility_use WHERE attendance_record_id = v_att_id) THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        INSERT INTO ldc_event.feedback_eligibility_use (
            feedback_eligibility_use_id, eligibility_finding, attendance_record_id
        ) VALUES (
            gen_random_uuid(), 'consumed', v_att_id
        );

        -- Detached non-editable V1 feedback (D030/D040): no link to registration or student.
        v_feedback_id := gen_random_uuid();
        INSERT INTO ldc_event.event_feedback (
            event_feedback_id, submitted_at, rating, recommendation, comment, event_id
        ) VALUES (
            v_feedback_id, v_now, v_rating, v_rec, v_comment, v_event_id
        );

        PERFORM ldc_service.write_audit(v_person_id, 'events.feedback.submitted', 'event_feedback', v_feedback_id, p_correlation, 'detached', 'authorized');
        RETURN jsonb_build_object('feedback_id', v_feedback_id, 'event_id', v_event_id, 'submitted_at', v_now);

    ELSIF p_operation = 'events.issue_certificate' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.certificates') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_reg_id := ldc_event_api.parse_uuid(p_body->>'registration_id');
        IF v_reg_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;

        SELECT er.event_registration_id, er.event_id, ap.certificate_enabled, ar.attendance_record_id
        INTO v_reg
        FROM ldc_event.event_registration er
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = er.admission_policy_id
        LEFT JOIN ldc_event.attendance_record ar ON ar.event_registration_id = er.event_registration_id
        WHERE er.event_registration_id = v_reg_id;

        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
        IF NOT v_reg.certificate_enabled OR v_reg.attendance_record_id IS NULL THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;
        IF ldc_event_api.effective_attendance_finding(v_reg.attendance_record_id) <> 'present' THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        SELECT * INTO v_cert FROM ldc_event.event_certificate
        WHERE attendance_record_id = v_reg.attendance_record_id
        ORDER BY issued_at DESC LIMIT 1;

        IF FOUND AND v_cert.issue_standing IN ('active', 'suspended') AND v_cert.revoked_at IS NULL THEN
            RETURN jsonb_build_object('certificate_id', v_cert.event_certificate_id, 'standing', v_cert.issue_standing);
        END IF;

        v_cert_id := gen_random_uuid();
        INSERT INTO ldc_event.event_certificate (
            event_certificate_id, issued_at, issue_standing, issue_basis,
            attendance_record_id, rendition_asset_id, replaced_certificate_id
        ) VALUES (
            v_cert_id, v_now, 'active', COALESCE(NULLIF(btrim(p_body->>'issue_basis'), ''), 'attendance_verified'),
            v_reg.attendance_record_id,
            ldc_event_api.parse_uuid(p_body->>'rendition_asset_id'),
            CASE WHEN v_cert.event_certificate_id IS NOT NULL THEN v_cert.event_certificate_id ELSE NULL END
        );

        INSERT INTO ldc_event.certificate_status_event (
            certificate_status_event_id, event_certificate_id, decider_actor_id,
            occurred_at, outcome, reason
        ) VALUES (
            gen_random_uuid(), v_cert_id, v_hist_actor, v_now, 'issued',
            COALESCE(NULLIF(btrim(p_body->>'issue_basis'), ''), 'Attendance verified')
        );

        PERFORM ldc_service.write_audit(v_person_id, 'events.certificate.issued', 'event_certificate', v_cert_id, p_correlation, 'active', 'authorized');
        PERFORM ldc_event_api.emit_outbox('certificate.issued', v_cert_id, p_correlation, v_now);

        RETURN jsonb_build_object('certificate_id', v_cert_id, 'registration_id', v_reg_id, 'standing', 'active', 'issued_at', v_now);

    ELSIF p_operation = 'events.update_certificate_status' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.certificates') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_cert_id := ldc_event_api.parse_uuid(p_body->>'certificate_id');
        v_finding := p_body->>'outcome';
        v_reason := NULLIF(btrim(p_body->>'reason'), '');
        IF v_cert_id IS NULL OR v_reason IS NULL OR v_finding NOT IN ('suspended', 'cleared', 'revoked') THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        SELECT * INTO v_cert FROM ldc_event.event_certificate WHERE event_certificate_id = v_cert_id;
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
        IF v_cert.revoked_at IS NOT NULL AND v_finding <> 'revoked' THEN
            RETURN '{"error":"conflict"}'::jsonb;
        END IF;

        UPDATE ldc_event.event_certificate
        SET issue_standing = CASE v_finding WHEN 'cleared' THEN 'active' ELSE v_finding END,
            revoked_at = CASE WHEN v_finding = 'revoked' THEN COALESCE(revoked_at, v_now) ELSE revoked_at END
        WHERE event_certificate_id = v_cert_id;

        INSERT INTO ldc_event.certificate_status_event (
            certificate_status_event_id, event_certificate_id, decider_actor_id,
            occurred_at, outcome, reason
        ) VALUES (
            gen_random_uuid(), v_cert_id, v_hist_actor, v_now, v_finding, v_reason
        );

        PERFORM ldc_service.write_audit(v_person_id, 'events.certificate.' || v_finding, 'event_certificate', v_cert_id, p_correlation, v_reason, 'authorized');
        RETURN jsonb_build_object('certificate_id', v_cert_id, 'outcome', v_finding, 'standing', CASE v_finding WHEN 'cleared' THEN 'active' ELSE v_finding END);
    END IF;

    RETURN '{"error":"invalid_input"}'::jsonb;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_event_api.event_attendees(jsonb, uuid),
    ldc_event_api.my_certificate(jsonb, uuid),
    ldc_event_api.attendance_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;

RESET ROLE;
