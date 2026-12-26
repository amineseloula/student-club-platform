-- Package C final acceptance corrections. Apply after amended 053 and 054.
SET LOCAL search_path = pg_catalog;
-- Existing installations of the PR75 preview already validated the earlier constraints.
ALTER TABLE ldc_comms.correspondence_attempt ADD COLUMN IF NOT EXISTS legacy_outcome text,
    ADD COLUMN IF NOT EXISTS legacy_direction text;
DROP INDEX ldc_comms.uk_comms_attempt_provider_ref;
CREATE UNIQUE INDEX uk_comms_attempt_provider_ref ON ldc_comms.correspondence_attempt(provider_namespace, external_message_ref)
    WHERE direction = 'inbound' AND legacy_outcome IS NULL AND provider_namespace IS NOT NULL AND external_message_ref IS NOT NULL;
ALTER TABLE ldc_comms.announcement_edition ADD COLUMN revision_number bigint GENERATED ALWAYS AS IDENTITY;
CREATE UNIQUE INDEX comms_edition_revision ON ldc_comms.announcement_edition(revision_number);
UPDATE ldc_comms.reminder_rule SET enabled = false WHERE advance_interval <= 0;
ALTER TABLE ldc_comms.reminder_rule ADD CONSTRAINT positive_enabled_offset CHECK (NOT enabled OR advance_interval > 0);
ALTER TABLE ldc_comms.reminder_occurrence DROP CONSTRAINT ck_c12_standing,
    ADD CONSTRAINT ck_c12_standing CHECK (reminder_standing IN
        ('scheduled','delivered','superseded','cancelled','suppressed','uncertain','failed'));
DROP INDEX ldc_comms.uk_comms_reminder_revision;
CREATE UNIQUE INDEX uk_comms_reminder_revision ON ldc_comms.reminder_occurrence
    (reminder_rule_id, event_registration_id, schedule_start, schedule_effective_from)
    WHERE reminder_standing IN ('scheduled','delivered','failed','uncertain','suppressed');

GRANT SELECT (requested_at) ON ldc_event.event_registration TO ldc_comms_owner;
SET LOCAL ROLE ldc_comms_owner;

-- Use the authoritative standing and transition timestamp. A later B event can supply its own immutable reference.
CREATE FUNCTION ldc_comms_api.registration_revision(p_registration uuid) RETURNS text
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT registration_standing || ':' || extract(epoch FROM
        CASE registration_standing WHEN 'confirmed' THEN confirmed_at WHEN 'cancelled' THEN cancelled_at
            ELSE requested_at END)::text
    FROM ldc_event.event_registration WHERE event_registration_id = p_registration
$$;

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
    SELECT notification_id, outcome_description INTO v_note_id, v_finding FROM ldc_comms.notification
    WHERE person_id = v_person AND outcome_occurrence = v_occurrence;
    v_replayed := FOUND;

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
        v_note_id, v_person, coalesce(p_body->'channels', '["in_app","email"]'::jsonb), v_now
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
           n.recipient_snapshot_id, n.reminder_occurrence_id, n.outcome_occurrence, n.event_registration_id, t.essential
    INTO v_row
    FROM ldc_comms.notification_delivery d
    JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
    JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id = n.template_edition_id
    WHERE d.notification_delivery_id = p_delivery;
    IF NOT FOUND THEN RETURN false; END IF;

    IF ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', v_row.person_id, p_at) IS NOT TRUE THEN
        RETURN false;
    END IF;

    IF v_row.outcome_occurrence LIKE 'event_registration:%'
       AND v_row.outcome_occurrence IS DISTINCT FROM ('event_registration:' || v_row.event_registration_id || ':' ||
           ldc_comms_api.registration_revision(v_row.event_registration_id)) THEN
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
CREATE OR REPLACE FUNCTION ldc_comms_api.factual_notice_summary(p_outcome text, p_locale text)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'language', CASE WHEN p_locale IN ('en', 'fr', 'ar') THEN p_locale ELSE 'en' END,
        'direction', CASE WHEN p_locale = 'ar' THEN 'rtl' ELSE 'ltr' END,
        'code', p_outcome,
        'text', CASE p_outcome
            WHEN 'student_verification.verified' THEN CASE p_locale WHEN 'fr' THEN 'Votre identité étudiante a été vérifiée.' WHEN 'ar' THEN 'تم التحقق من هويتك الطلابية.' ELSE 'Your student identity has been verified.' END
            WHEN 'student_verification.rejected' THEN CASE p_locale WHEN 'fr' THEN 'Votre demande de vérification étudiante a été refusée.' WHEN 'ar' THEN 'تم رفض طلب التحقق من هويتك الطلابية.' ELSE 'Your student verification request was rejected.' END
            WHEN 'membership.renewed' THEN CASE p_locale WHEN 'fr' THEN 'Votre adhésion annuelle a été renouvelée.' WHEN 'ar' THEN 'تم تجديد عضويتك السنوية.' ELSE 'Your annual membership has been renewed.' END
            WHEN 'membership.approved' THEN CASE p_locale WHEN 'fr' THEN 'Votre adhésion annuelle a été approuvée.' WHEN 'ar' THEN 'تمت الموافقة على عضويتك السنوية.' ELSE 'Your annual membership has been approved.' END
            WHEN 'membership.rejected' THEN CASE p_locale WHEN 'fr' THEN 'Votre demande d’adhésion a été refusée.' WHEN 'ar' THEN 'تم رفض طلب العضوية.' ELSE 'Your membership request was rejected.' END
            WHEN 'payment.verified' THEN CASE p_locale WHEN 'fr' THEN 'Votre paiement a été vérifié. La validation comptable reste distincte.' WHEN 'ar' THEN 'تم التحقق من دفعتك. يبقى الترحيل المحاسبي منفصلا.' ELSE 'Your payment has been verified. Accounting posting remains separate.' END
            WHEN 'payment.verification_rejected' THEN CASE p_locale WHEN 'fr' THEN 'La vérification de votre paiement n’a pas abouti.' WHEN 'ar' THEN 'لم ينجح التحقق من دفعتك.' ELSE 'Your payment could not be verified.' END
            WHEN 'waiver.approved' THEN CASE p_locale WHEN 'fr' THEN 'Votre demande de remise a été approuvée.' WHEN 'ar' THEN 'تمت الموافقة على طلب الإعفاء.' ELSE 'Your fee waiver request has been approved.' END
            WHEN 'waiver.rejected' THEN CASE p_locale WHEN 'fr' THEN 'Votre demande de remise a été refusée.' WHEN 'ar' THEN 'تم رفض طلب الإعفاء.' ELSE 'Your fee waiver request was rejected.' END
            WHEN 'registration.confirmed' THEN CASE p_locale WHEN 'fr' THEN 'Votre inscription à l’événement est confirmée.' WHEN 'ar' THEN 'تم تأكيد تسجيلك في الفعالية.' ELSE 'Your event registration is confirmed.' END
            WHEN 'registration.cancelled' THEN CASE p_locale WHEN 'fr' THEN 'Votre inscription à l’événement a été annulée.' WHEN 'ar' THEN 'تم إلغاء تسجيلك في الفعالية.' ELSE 'Your event registration has been cancelled.' END
            WHEN 'reservation.expired' THEN CASE p_locale WHEN 'fr' THEN 'Votre réservation non réglée a expiré. Cela ne constitue pas un remboursement.' WHEN 'ar' THEN 'انتهت صلاحية حجزك غير المدفوع. هذا لا يعني استرداد المبلغ.' ELSE 'Your unpaid reservation has expired. This does not confirm any refund.' END
            WHEN 'waitlist.promoted' THEN CASE p_locale WHEN 'fr' THEN 'Une place s’est libérée et vous a été attribuée en liste d’attente.' WHEN 'ar' THEN 'توفر مقعد وتمت ترقيتك من قائمة الانتظار.' ELSE 'A seat has been allocated to you from the waitlist.' END
            WHEN 'refund_review.opened' THEN CASE p_locale WHEN 'fr' THEN 'Un examen de remboursement a été ouvert. Aucun remboursement n’est encore effectué.' WHEN 'ar' THEN 'تم فتح مراجعة استرداد. لم يتم تنفيذ أي استرداد بعد.' ELSE 'A refund review has been opened. No refund has been executed.' END
            WHEN 'refund_review.updated' THEN CASE p_locale WHEN 'fr' THEN 'Votre dossier d’examen de remboursement a été mis à jour. Aucun paiement final n’est confirmé.' WHEN 'ar' THEN 'تم تحديث ملف مراجعة الاسترداد. لم يتم تأكيد أي دفع نهائي.' ELSE 'Your refund review has been updated. No payout is confirmed.' END
            WHEN 'event.reminder' THEN CASE p_locale WHEN 'fr' THEN 'Rappel : un événement auquel vous êtes inscrit approche.' WHEN 'ar' THEN 'تذكير: فعالية مسجل بها تقترب.' ELSE 'Reminder: an event you are registered for is coming up.' END
            WHEN 'announcement.published' THEN CASE p_locale WHEN 'fr' THEN 'Une nouvelle annonce du club est disponible.' WHEN 'ar' THEN 'يتوفر إعلان جديد من النادي.' ELSE 'A new club announcement is available.' END
            ELSE CASE p_locale WHEN 'fr' THEN 'Vous avez une nouvelle notification.' WHEN 'ar' THEN 'لديك إشعار جديد.' ELSE 'You have a new notification.' END
        END
    )
$$;
CREATE OR REPLACE FUNCTION ldc_comms_api.reminder_command(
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

        IF v_offsets IS NULL OR cardinality(v_offsets) = 0 OR EXISTS (SELECT 1 FROM unnest(v_offsets) o WHERE o <= 0 OR o > 2592000) THEN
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
CREATE OR REPLACE FUNCTION ldc_comms_api.refresh_reminder_outcome(p_delivery uuid)
RETURNS void LANGUAGE sql SET search_path = pg_catalog AS $$
    UPDATE ldc_comms.reminder_occurrence ro
    SET reminder_standing = CASE
        WHEN outcomes.delivered THEN 'delivered'
        WHEN outcomes.uncertain THEN 'uncertain'
        WHEN outcomes.failed THEN 'failed'
        ELSE 'suppressed'
    END
    FROM (
        SELECT n.reminder_occurrence_id, bool_or(d.delivery_outcome = 'delivered') AS delivered,
               bool_or(d.delivery_outcome = 'uncertain') AS uncertain,
               bool_or(d.delivery_outcome = 'failed') AS failed,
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
CREATE OR REPLACE FUNCTION ldc_comms_api.claim_job(p_lease_seconds integer)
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
            UPDATE ldc_comms.notification_delivery SET delivery_outcome = 'failed', outcome_time = v_now
            WHERE notification_delivery_id = (v_payload->>'delivery_id')::uuid;
            PERFORM ldc_comms_api.refresh_reminder_outcome((v_payload->>'delivery_id')::uuid);
            UPDATE ldc_comms.correspondence_attempt SET outcome = 'failed' WHERE job_id = v_job.job_id;
            UPDATE ldc_comms.correspondence_item SET delivery_finding = 'failed'
            WHERE correspondence_item_id = (v_payload->>'item_id')::uuid;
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

CREATE FUNCTION ldc_comms_api.retire_approval() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    UPDATE ldc_comms.announcement_edition SET release_stage = 'archived', archived_at = NEW.invalidated_at,
        scheduled_for = NULL WHERE announcement_edition_id = NEW.announcement_edition_id AND release_stage = 'scheduled';
    RETURN NEW;
END;
$$;
CREATE FUNCTION ldc_comms_api.cancel_publication_intent() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    UPDATE ldc_ops.transactional_outbox SET state = 'cancelled' WHERE intent_id = NEW.intent_id;
    RETURN NEW;
END;
$$;
RESET ROLE;
CREATE TRIGGER retire_schedule AFTER UPDATE OF invalidated_at ON ldc_comms.announcement_schedule_approval
FOR EACH ROW WHEN (OLD.invalidated_at IS NULL AND NEW.invalidated_at IS NOT NULL)
EXECUTE FUNCTION ldc_comms_api.retire_approval();
CREATE TRIGGER cancel_publication_intent AFTER UPDATE OF state ON ldc_ops.background_job
FOR EACH ROW WHEN (NEW.work_kind = 'announcement.publish.synthetic.v1' AND NEW.state = 'cancelled')
EXECUTE FUNCTION ldc_comms_api.cancel_publication_intent();
SET LOCAL ROLE ldc_comms_owner;
CREATE OR REPLACE FUNCTION ldc_comms_api.announcement_command(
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
            SELECT jsonb_agg(to_jsonb(r) ORDER BY r.revision_number DESC)
            FROM (
                SELECT
                    a.announcement_id,
                    e.revision_number,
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
                  AND (p_body->>'before_revision' IS NULL OR e.revision_number < (p_body->>'before_revision')::bigint)
                ORDER BY e.revision_number DESC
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
            IF v_edition.release_stage = 'draft' THEN
                UPDATE ldc_comms.announcement_edition SET release_stage='archived', archived_at=v_now
                WHERE announcement_edition_id=v_src_edition;
            END IF;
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
        SET release_stage = 'scheduled', archived_at = NULL, scheduled_for = v_sched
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
CREATE OR REPLACE FUNCTION ldc_comms_api.publish_edition_internal(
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
    SET release_stage = 'published', archived_at = NULL, scheduled_for = NULL, published_at = v_now, published_by_actor_id = v_hist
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
CREATE OR REPLACE FUNCTION ldc_comms_api.execute_scheduled_publish(p_job uuid, p_lease uuid)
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
    IF ldc_access.institutional_account_available_v1('https://auth.fixture.invalid/auth/v1', v_approver_person, v_now)
       AND EXISTS (
           SELECT 1 FROM ldc_access.announcement_identity_matches_v1(true, false, ARRAY[]::text[], v_approver_person)
           WHERE verified_match
       ) AND EXISTS (
           SELECT 1 FROM ldc_identity.role_grant rg
           JOIN ldc_identity.role_permission rp ON rp.role_designation = rg.role_id
           JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
           WHERE rg.person_id = v_approver_person AND rg.revoked_at IS NULL
             AND rg.granted_at <= v_now AND rg.starts_at <= v_now AND (rg.ends_at IS NULL OR v_now < rg.ends_at)
             AND rp.effective_from <= v_now AND (rp.effective_until IS NULL OR v_now < rp.effective_until)
             AND p.permission_designation = 'communications.publish' AND p.permitted_operation = 'publish'
             AND p.resource_scope = 'announcement'
       ) THEN
        BEGIN
            PERFORM ldc_comms_api.publish_edition_internal(v_edition.announcement_edition_id, v_approver_person,
                coalesce((v_payload->>'correlation_id')::uuid, gen_random_uuid()), 'scheduled_publish');
            RETURN 'succeeded';
        EXCEPTION WHEN raise_exception OR insufficient_privilege THEN
            IF SQLERRM NOT IN ('attachment_not_cleared', 'edition_immutable', 'translation_required',
                               'audience_required', 'invalid_audience_role', 'invalid_audience_event') THEN RAISE; END IF;
        END;
    END IF;
    UPDATE ldc_comms.announcement_schedule_approval SET invalidated_at = v_now
    WHERE announcement_schedule_approval_id = v_approval.announcement_schedule_approval_id AND invalidated_at IS NULL;
    RETURN 'suppressed';
END;
$$;
CREATE OR REPLACE FUNCTION ldc_comms_api.contact_command(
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
                    'message', i.message, 'external_correspondent', i.external_correspondent,
                    'recorded_at', i.recorded_at,
                    'delivery_finding', i.delivery_finding,
                    'message_order', i.message_order,
                    'handler_actor_id', i.handler_actor_id,
                    'attempts', coalesce((
                        SELECT jsonb_agg(jsonb_build_object(
                            'attempt_id', a.correspondence_attempt_id,
                            'attempt_time', a.attempt_time,
                            'direction', a.direction,
                            'outcome', a.outcome, 'legacy_outcome', a.legacy_outcome,
                            'provider_namespace', a.provider_namespace,
                            'external_message_ref', a.external_message_ref,
                            'resolved_at', a.resolved_at, 'resolver_actor_id', a.resolver_actor_id,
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
                'message', a.inbound_message, 'sender', a.inbound_sender,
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

-- Reconcile earlier preview projections where the recorded operational evidence is decisive.
UPDATE ldc_ops.transactional_outbox o SET state='cancelled'
FROM ldc_ops.background_job j WHERE j.intent_id=o.intent_id AND o.producer_module='communications'
  AND j.work_kind='announcement.publish.synthetic.v1' AND j.state='cancelled' AND o.state='pending';
UPDATE ldc_comms.announcement_schedule_approval a SET invalidated_at=statement_timestamp()
FROM ldc_ops.transactional_outbox o JOIN ldc_ops.background_job j USING (intent_id)
WHERE j.work_kind='announcement.publish.synthetic.v1' AND j.state IN ('suppressed','failed','cancelled')
  AND o.producer_module='communications' AND o.effect_ref=a.announcement_schedule_approval_id::text
  AND a.invalidated_at IS NULL;
UPDATE ldc_comms.announcement_edition e SET release_stage='archived', scheduled_for=NULL, archived_at=statement_timestamp()
WHERE e.release_stage='scheduled' AND NOT EXISTS (
    SELECT 1 FROM ldc_comms.announcement_schedule_approval a WHERE a.announcement_edition_id=e.announcement_edition_id
    AND a.invalidated_at IS NULL);
UPDATE ldc_comms.correspondence_attempt a SET outcome='failed' FROM ldc_ops.background_job j
WHERE a.job_id=j.job_id AND j.state='failed' AND a.outcome IN ('queued','transient');
UPDATE ldc_comms.correspondence_item i SET delivery_finding='failed' FROM ldc_comms.correspondence_attempt a
WHERE i.correspondence_item_id=a.correspondence_item_id AND a.job_id IS NOT NULL AND a.outcome='failed'
  AND i.delivery_finding IN ('queued','transient');

REVOKE ALL ON FUNCTION ldc_comms_api.registration_revision(uuid), ldc_comms_api.retire_approval(), ldc_comms_api.cancel_publication_intent() FROM PUBLIC;
RESET ROLE;
