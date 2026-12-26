-- Work Package C (051): Notification preferences (serialized LC-RC20),
-- full inbox/history (read/unread/mark-all), template edition resolution,
-- producer-event intake (A/B/E committed refs), and fenced synthetic delivery.
SET LOCAL search_path = pg_catalog;

-- 1. Least-privilege table grants on notification tables and delivery dedupe.
GRANT SELECT, INSERT, UPDATE ON
    ldc_comms.notification,
    ldc_comms.notification_preference,
    ldc_comms.notification_delivery
TO ldc_comms_owner;
GRANT SELECT ON ldc_comms.notification_template_edition TO ldc_comms_owner;
GRANT SELECT, INSERT ON ldc_ops.delivery_deduplication TO ldc_comms_owner;

-- Read-only source verification grants for FR-COM-006 producer references (no writes to A/B/E).
GRANT SELECT (verification_decision_id, finding, decided_at, verification_request_id)
    ON ldc_identity.verification_decision TO ldc_comms_owner;
GRANT SELECT (verification_request_id, student_identity_id)
    ON ldc_identity.verification_request TO ldc_comms_owner;
GRANT SELECT (membership_decision_id, outcome, decision_time, membership_request_id)
    ON ldc_identity.membership_decision TO ldc_comms_owner;
GRANT SELECT (membership_request_id, student_identity_id, request_kind)
    ON ldc_identity.membership_request TO ldc_comms_owner;
GRANT SELECT (payment_verification_id, finding, checked_at, payment_receipt_id)
    ON ldc_finance.payment_verification TO ldc_comms_owner;
GRANT SELECT (payment_receipt_id, payer_person_id)
    ON ldc_finance.payment_receipt TO ldc_comms_owner;
GRANT SELECT (waiver_decision_id, decision, decision_time, waiver_proposal_id)
    ON ldc_finance.waiver_decision TO ldc_comms_owner;
GRANT SELECT (waiver_proposal_id, obligation_id)
    ON ldc_finance.waiver_proposal TO ldc_comms_owner;
GRANT SELECT (refund_review_id, review_standing, review_cause, opened_at, obligation_id)
    ON ldc_finance.refund_review TO ldc_comms_owner;
GRANT SELECT (financial_obligation_id, annual_membership_id, event_registration_id)
    ON ldc_finance.financial_obligation TO ldc_comms_owner;
GRANT SELECT (annual_membership_id, membership_identity_id)
    ON ldc_identity.annual_membership TO ldc_comms_owner;
GRANT SELECT (membership_identity_id, student_identity_id)
    ON ldc_identity.membership_identity TO ldc_comms_owner;
GRANT SELECT (seat_reservation_id, event_registration_id, released_at, release_basis, payment_due)
    ON ldc_event.seat_reservation TO ldc_comms_owner;
GRANT SELECT (waitlist_entry_id, event_registration_id, queue_standing, promoted_at)
    ON ldc_event.waitlist_entry TO ldc_comms_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_comms.notification',
        'ldc_comms.notification_preference',
        'ldc_comms.notification_delivery'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_insert ON %s FOR INSERT TO ldc_comms_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY comms_api_update ON %s FOR UPDATE TO ldc_comms_owner USING (true) WITH CHECK (true)', tab);
    END LOOP;

    CREATE POLICY comms_api_select ON ldc_comms.notification_template_edition FOR SELECT TO ldc_comms_owner USING (true);

    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.verification_decision',
        'ldc_identity.verification_request',
        'ldc_identity.membership_decision',
        'ldc_identity.membership_request',
        'ldc_finance.payment_verification',
        'ldc_finance.payment_receipt',
        'ldc_finance.waiver_decision',
        'ldc_finance.waiver_proposal',
        'ldc_finance.refund_review',
        'ldc_finance.financial_obligation',
        'ldc_identity.annual_membership',
        'ldc_identity.membership_identity',
        'ldc_event.seat_reservation',
        'ldc_event.waitlist_entry'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY comms_api_select ON %s FOR SELECT TO ldc_comms_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

CREATE POLICY comms_dedupe_select ON ldc_ops.delivery_deduplication FOR SELECT TO ldc_comms_owner
    USING (dispatch_key LIKE 'comms:%');
CREATE POLICY comms_dedupe_insert ON ldc_ops.delivery_deduplication FOR INSERT TO ldc_comms_owner
    WITH CHECK (dispatch_key LIKE 'comms:%');

ALTER TABLE ldc_comms.notification_preference
    ADD CONSTRAINT ck_c08_channel CHECK (channel IN ('in_app', 'email'));
ALTER TABLE ldc_comms.notification_delivery
    ADD CONSTRAINT ck_c10_channel CHECK (channel IN ('in_app', 'email'));

CREATE INDEX idx_comms_pref_lookup ON ldc_comms.notification_preference
    (person_id, template_edition_id, channel, changed_at DESC, notification_preference_id DESC);

SET LOCAL ROLE ldc_comms_owner;

-- Resolve latest effective preference row (LC-RC20). Defaults to false (opt-in) for optional templates.
CREATE FUNCTION ldc_comms_api.preference_enabled(
    p_person uuid, p_template uuid, p_channel text, p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((
        SELECT t.essential OR coalesce((
            SELECT np.optional_delivery_enabled
            FROM ldc_comms.notification_preference np
            WHERE np.person_id = p_person
              AND np.template_edition_id = p_template
              AND np.channel = p_channel
              AND np.changed_at <= p_at
            ORDER BY np.changed_at DESC, np.notification_preference_id DESC
            LIMIT 1
        ), false)
        FROM ldc_comms.notification_template_edition t
        WHERE t.notification_template_edition_id = p_template
    ), false)
$$;

-- Eligibility gate checked at dispatch preparation AND completion.
CREATE FUNCTION ldc_comms_api.eligible_delivery(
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

    -- Restricted announcement notification requires original inclusion AND current match.
    IF v_row.recipient_snapshot_id IS NOT NULL THEN
        SELECT s.announcement_edition_id INTO v_edition
        FROM ldc_comms.recipient_snapshot s WHERE s.recipient_snapshot_id = v_row.recipient_snapshot_id;
        IF v_edition IS NULL OR NOT ldc_comms_api.person_matches_original_edition(v_edition, v_row.person_id, p_at) THEN
            RETURN false;
        END IF;
    END IF;

    IF NOT v_row.essential AND NOT ldc_comms_api.preference_enabled(v_row.person_id, v_row.template_edition_id, v_row.channel, p_at) THEN
        RETURN false;
    END IF;
    RETURN true;
END;
$$;

-- Factual wording helper: NEVER reports refund review as repayment or rejected payment as verified.
CREATE FUNCTION ldc_comms_api.factual_notice_summary(p_outcome text, p_locale text)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'language', CASE WHEN p_locale IN ('en', 'fr', 'ar') THEN p_locale ELSE 'en' END,
        'direction', CASE WHEN p_locale = 'ar' THEN 'rtl' ELSE 'ltr' END,
        'code', p_outcome,
        'text', CASE p_outcome
            WHEN 'student_verification.verified' THEN CASE p_locale WHEN 'fr' THEN 'Votre identité étudiante a été vérifiée.' WHEN 'ar' THEN 'تم التحقق من هويتك الطلابية.' ELSE 'Your student identity has been verified.' END
            WHEN 'student_verification.rejected' THEN CASE p_locale WHEN 'fr' THEN 'Votre demande de vérification étudiante a été refusée.' WHEN 'ar' THEN 'تم رفض طلب التحقق من هويتك الطلابية.' ELSE 'Your student verification request was rejected.' END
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

-- Preferences API (FR-COM-004): owner-only, mandatory locked server-side, serialized writes (LC-RC20).
CREATE FUNCTION ldc_comms_api.preference_command(
    p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person uuid;
    v_now timestamptz := clock_timestamp();
    v_item jsonb;
    v_template ldc_comms.notification_template_edition%ROWTYPE;
    v_channel text;
    v_enabled boolean;
    v_expected timestamptz;
    v_latest ldc_comms.notification_preference%ROWTYPE;
BEGIN
    IF p_correlation IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;
    IF p_operation = 'get' THEN
        v_actor := ldc_comms_api.require_actor_read(p_identity);
        v_person := (v_actor->>'person_id')::uuid;
        IF p_body ? 'person_id' AND (p_body->>'person_id')::uuid <> v_person THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
        RETURN coalesce((
            SELECT jsonb_agg(to_jsonb(r) ORDER BY r.purpose, r.channel)
            FROM (
                SELECT
                    t.notification_template_edition_id AS template_edition_id,
                    t.purpose,
                    t.essential,
                    t.wording_guidance,
                    ch.channel,
                    CASE WHEN t.essential THEN true ELSE coalesce(np.optional_delivery_enabled, false) END AS enabled,
                    np.changed_at AS updated_at
                FROM (
                    SELECT DISTINCT ON (purpose) *
                    FROM ldc_comms.notification_template_edition
                    WHERE effective_from <= v_now
                    ORDER BY purpose, effective_from DESC
                ) t
                CROSS JOIN (VALUES ('in_app'), ('email')) AS ch(channel)
                LEFT JOIN LATERAL (
                    SELECT p.optional_delivery_enabled, p.changed_at
                    FROM ldc_comms.notification_preference p
                    WHERE p.person_id = v_person
                      AND p.template_edition_id = t.notification_template_edition_id
                      AND p.channel = ch.channel
                    ORDER BY p.changed_at DESC, p.notification_preference_id DESC
                    LIMIT 1
                ) np ON true
            ) r
        ), '[]'::jsonb);

    ELSIF p_operation = 'put' THEN
        v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.preferences.put');
        v_person := (v_actor->>'person_id')::uuid;
        IF p_body ? 'person_id' AND (p_body->>'person_id')::uuid <> v_person THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;

        FOR v_item IN SELECT * FROM jsonb_array_elements(coalesce(p_body->'preferences', '[]'::jsonb)) LOOP
            v_channel := v_item->>'channel';
            v_enabled := (v_item->>'enabled')::boolean;
            v_expected := (v_item->>'expected_updated_at')::timestamptz;
            IF v_channel IS NULL OR v_channel NOT IN ('in_app', 'email') OR v_enabled IS NULL THEN
                PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
            END IF;
            SELECT * INTO v_template FROM ldc_comms.notification_template_edition
            WHERE notification_template_edition_id = (v_item->>'template_edition_id')::uuid;
            IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;

            IF v_template.essential AND NOT v_enabled THEN
                PERFORM ldc_comms_api.raise_err('essential_preference_locked');
            END IF;

            -- Serialize writes per (person, template_edition, channel) because C08 has no unique constraint.
            PERFORM pg_advisory_xact_lock(
                51,
                hashtext(v_person::text || ':' || v_template.notification_template_edition_id::text || ':' || v_channel)
            );

            SELECT * INTO v_latest FROM ldc_comms.notification_preference
            WHERE person_id = v_person
              AND template_edition_id = v_template.notification_template_edition_id
              AND channel = v_channel
            ORDER BY changed_at DESC, notification_preference_id DESC
            LIMIT 1;

            IF v_item ? 'expected_updated_at' AND v_latest.changed_at IS DISTINCT FROM v_expected THEN
                PERFORM ldc_comms_api.raise_err('conflict');
            END IF;

            INSERT INTO ldc_comms.notification_preference(
                notification_preference_id, channel, optional_delivery_enabled, changed_at, person_id, template_edition_id
            ) VALUES (
                gen_random_uuid(), v_channel, v_enabled, clock_timestamp(), v_person, v_template.notification_template_edition_id
            );
        END LOOP;

        PERFORM ldc_service.write_audit(v_person, 'comms.preferences.updated', 'person',
            v_person, p_correlation, 'owner_preference_update', 'notifications.self');
        RETURN ldc_comms_api.preference_command(p_identity, 'get', '{}'::jsonb, p_correlation);
    END IF;

    PERFORM ldc_comms_api.raise_err('invalid_operation', '22023');
    RETURN NULL;
END;
$$;

-- Notification inbox/history (FR-COM-005): owner-only, cursor-paginated, unread filter, mark read/unread/all-read.
CREATE FUNCTION ldc_comms_api.notification_command(
    p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person uuid;
    v_now timestamptz := clock_timestamp();
    v_limit integer;
    v_before timestamptz;
    v_before_id uuid;
    v_unread_only boolean;
    v_note_id uuid;
    v_read boolean;
    v_updated integer := 0;
    v_unread_count bigint := 0;
BEGIN
    IF p_correlation IS NULL THEN PERFORM ldc_comms_api.raise_err('invalid_input', '22023'); END IF;
    IF p_operation = 'list' THEN
        v_actor := ldc_comms_api.require_actor_read(p_identity);
    ELSE
        v_actor := ldc_comms_api.require_actor_command(p_identity, 'comms.notification.' || p_operation);
    END IF;
    v_person := (v_actor->>'person_id')::uuid;

    IF p_operation = 'list' THEN
        v_limit := least(100, greatest(1, coalesce((p_body->>'limit')::integer, 20)));
        v_before := (p_body->>'before')::timestamptz;
        v_before_id := (p_body->>'before_id')::uuid;
        v_unread_only := coalesce((p_body->>'unread_only')::boolean, false);
        IF (v_before IS NULL) <> (v_before_id IS NULL) THEN
            PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
        END IF;

        SELECT count(*) INTO v_unread_count
        FROM ldc_comms.notification n
        WHERE n.person_id = v_person AND n.read IS FALSE
          AND EXISTS (
              SELECT 1 FROM ldc_comms.notification_delivery d
              WHERE d.notification_id = n.notification_id AND d.channel = 'in_app' AND d.delivery_outcome = 'delivered'
          );

        RETURN jsonb_build_object(
            'unread_count', v_unread_count,
            'items', coalesce((
                SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC, r.notification_id DESC)
                FROM (
                    SELECT
                        n.notification_id,
                        n.created_at,
                        n.read,
                        n.read_changed_at,
                        n.language_code,
                        n.outcome_description,
                        t.purpose,
                        t.essential,
                        ldc_comms_api.factual_notice_summary(n.outcome_description, coalesce(p_body->>'locale', n.language_code::text)) AS content,
                        jsonb_strip_nulls(jsonb_build_object(
                            'verification_decision_id', n.verification_decision_id,
                            'membership_decision_id', n.membership_decision_id,
                            'payment_verification_id', n.payment_verification_id,
                            'waiver_decision_id', n.waiver_decision_id,
                            'event_registration_id', n.event_registration_id,
                            'seat_reservation_id', n.seat_reservation_id,
                            'waitlist_entry_id', n.waitlist_entry_id,
                            'refund_review_id', n.refund_review_id,
                            'announcement_edition_id', (
                                SELECT announcement_edition_id FROM ldc_comms.recipient_snapshot
                                WHERE recipient_snapshot_id = n.recipient_snapshot_id
                            ),
                            'reminder_occurrence_id', n.reminder_occurrence_id
                        )) AS reference,
                        coalesce((
                            SELECT jsonb_agg(jsonb_build_object(
                                'delivery_id', d.notification_delivery_id,
                                'channel', d.channel,
                                'outcome', d.delivery_outcome,
                                'submitted_at', d.submitted_at,
                                'outcome_time', d.outcome_time
                            ) ORDER BY d.channel)
                            FROM ldc_comms.notification_delivery d WHERE d.notification_id = n.notification_id
                        ), '[]'::jsonb) AS deliveries
                    FROM ldc_comms.notification n
                    JOIN ldc_comms.notification_template_edition t ON t.notification_template_edition_id = n.template_edition_id
                    WHERE n.person_id = v_person
                      AND EXISTS (
                          SELECT 1 FROM ldc_comms.notification_delivery d
                          WHERE d.notification_id = n.notification_id AND d.channel = 'in_app' AND d.delivery_outcome = 'delivered'
                      )
                      AND (NOT v_unread_only OR n.read IS FALSE)
                      AND (v_before IS NULL OR (n.created_at, n.notification_id) < (v_before, v_before_id))
                    ORDER BY n.created_at DESC, n.notification_id DESC
                    LIMIT v_limit + 1
                ) r
            ), '[]'::jsonb)
        );

    ELSIF p_operation = 'set_read' THEN
        v_note_id := (p_body->>'notification_id')::uuid;
        v_read := coalesce((p_body->>'read')::boolean, true);
        UPDATE ldc_comms.notification n
        SET read = v_read,
            read_changed_at = CASE WHEN n.read IS DISTINCT FROM v_read THEN v_now ELSE n.read_changed_at END
        WHERE n.notification_id = v_note_id
          AND n.person_id = v_person
          AND EXISTS (
              SELECT 1 FROM ldc_comms.notification_delivery d
              WHERE d.notification_id = n.notification_id AND d.channel = 'in_app' AND d.delivery_outcome = 'delivered'
          );
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        SELECT count(*) INTO v_unread_count
        FROM ldc_comms.notification n
        WHERE n.person_id = v_person AND n.read IS FALSE
          AND EXISTS (
              SELECT 1 FROM ldc_comms.notification_delivery d
              WHERE d.notification_id = n.notification_id AND d.channel = 'in_app' AND d.delivery_outcome = 'delivered'
          );
        RETURN jsonb_build_object('notification_id', v_note_id, 'read', v_read, 'unread_count', v_unread_count);

    ELSIF p_operation = 'read_all' THEN
        UPDATE ldc_comms.notification n
        SET read = true, read_changed_at = v_now
        WHERE n.person_id = v_person AND n.read IS FALSE
          AND EXISTS (
              SELECT 1 FROM ldc_comms.notification_delivery d
              WHERE d.notification_id = n.notification_id AND d.channel = 'in_app' AND d.delivery_outcome = 'delivered'
          );
        GET DIAGNOSTICS v_updated = ROW_COUNT;
        RETURN jsonb_build_object('marked_count', v_updated, 'unread_count', 0);
    END IF;

    PERFORM ldc_comms_api.raise_err('invalid_operation', '22023');
    RETURN NULL;
END;
$$;

-- Producer-event intake (FR-COM-006): validates ACTUAL committed DB row and derives
-- recipient person_id + factual outcome server-side. Never trusts client wording or person_id.
CREATE FUNCTION ldc_comms_api.stage_notice(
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
        SELECT s.person_id, d.outcome INTO v_person, v_finding
        FROM ldc_identity.membership_decision d
        JOIN ldc_identity.membership_request r ON r.membership_request_id = d.membership_request_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = r.student_identity_id
        WHERE d.membership_decision_id = v_source_id;
        IF NOT FOUND THEN PERFORM ldc_comms_api.raise_err('not_found'); END IF;
        v_mem_dec := v_source_id;
        v_purpose := 'account.membership.v1';
        v_outcome := CASE WHEN v_finding = 'approved' THEN 'membership.approved' ELSE 'membership.rejected' END;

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
        SELECT si.person_id, er.registration_standing INTO v_person, v_finding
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
    PERFORM pg_advisory_xact_lock(51, hashtext(v_occurrence));
    SELECT notification_id INTO v_note_id FROM ldc_comms.notification
    WHERE person_id = v_person AND outcome_occurrence = v_occurrence;
    v_replayed := FOUND;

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
                              'deliveries', v_created_deliveries);
END;
$$;

CREATE FUNCTION ldc_comms_api.stage_producer_notice(p_identity jsonb, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    IF p_identity IS NULL THEN PERFORM ldc_comms_api.raise_err('forbidden', '42501'); END IF;
    RETURN ldc_comms_api.stage_notice(p_identity, p_body, p_correlation);
END;
$$;

-- Worker: prepare a C-owned synthetic notification delivery (NO email addresses returned).
CREATE FUNCTION ldc_comms_api.prepare_comms_delivery(p_job uuid, p_lease uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_now timestamptz := clock_timestamp();
    v_detail jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    SELECT jsonb_build_object(
        'delivery_id', d.notification_delivery_id,
        'channel', d.channel,
        'language', n.language_code,
        'outcome', n.outcome_description,
        'content', ldc_comms_api.factual_notice_summary(n.outcome_description, n.language_code::text),
        'eligible', ldc_comms_api.eligible_delivery(d.notification_delivery_id, v_now)
    ) INTO v_detail
    FROM ldc_ops.background_job j
    JOIN ldc_ops.worker_lease l ON l.job_id = j.job_id
    JOIN ldc_ops.transactional_outbox o ON o.intent_id = j.intent_id
    JOIN ldc_comms.notification_delivery d ON d.notification_delivery_id = (o.protected_payload::jsonb->>'delivery_id')::uuid
    JOIN ldc_comms.notification n ON n.notification_id = d.notification_id
    WHERE j.job_id = p_job AND j.state = 'running'
      AND j.work_kind IN ('notification.comms.synthetic.v1', 'reminder.synthetic.v1')
      AND l.lease_id = p_lease AND l.worker_ref = session_user
      AND l.released_at IS NULL AND l.expires_at > v_now;
    RETURN v_detail;
END;
$$;

-- Worker: fenced finish for all C-owned jobs. Preserves uncertain outcomes without retry or false success.
CREATE FUNCTION ldc_comms_api.finish_job(
    p_job uuid, p_lease uuid, p_result text, p_delay integer
) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_job ldc_ops.background_job%ROWTYPE;
    v_lease ldc_ops.worker_lease%ROWTYPE;
    v_now timestamptz;
    v_final text := p_result;
    v_next text;
    v_delivery uuid;
    v_payload jsonb;
BEGIN
    PERFORM ldc_comms_api.require_synthetic('https://auth.fixture.invalid/auth/v1');
    IF p_result IS NULL OR p_result NOT IN ('succeeded', 'suppressed', 'transient', 'terminal', 'uncertain')
       OR p_delay IS NULL OR p_delay NOT BETWEEN 0 AND 3600 THEN
        PERFORM ldc_comms_api.raise_err('invalid_input', '22023');
    END IF;
    SELECT * INTO v_job FROM ldc_ops.background_job WHERE job_id = p_job FOR UPDATE;
    IF NOT FOUND OR v_job.state <> 'running' THEN RETURN false; END IF;
    SELECT * INTO v_lease FROM ldc_ops.worker_lease
    WHERE lease_id = p_lease AND job_id = p_job AND worker_ref = session_user;
    v_now := clock_timestamp();
    IF NOT FOUND OR v_lease.released_at IS NOT NULL OR v_lease.expires_at <= v_now THEN RETURN false; END IF;

    SELECT protected_payload::jsonb INTO v_payload FROM ldc_ops.transactional_outbox WHERE intent_id = v_job.intent_id;
    v_delivery := (v_payload->>'delivery_id')::uuid;

    IF v_final = 'succeeded' AND v_delivery IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM ldc_ops.job_attempt WHERE job_id = p_job
             AND attempt_number = v_lease.lease_generation AND outcome = 'capturing'
       )
       AND NOT ldc_comms_api.eligible_delivery(v_delivery, v_now) THEN
        v_final := 'suppressed';
    END IF;

    v_next := CASE
        WHEN v_final = 'transient' AND v_lease.lease_generation < v_job.attempt_limit THEN 'retry'
        WHEN v_final IN ('succeeded', 'suppressed', 'uncertain') THEN v_final
        ELSE 'failed'
    END;

    UPDATE ldc_ops.job_attempt
    SET outcome = v_final, finished_at = v_now,
        redacted_error = CASE WHEN v_final IN ('transient', 'terminal', 'uncertain') THEN v_final END
    WHERE job_id = p_job AND attempt_number = v_lease.lease_generation;

    UPDATE ldc_ops.worker_lease SET released_at = v_now WHERE lease_id = p_lease;
    UPDATE ldc_ops.background_job
    SET state = v_next,
        eligible_at = CASE WHEN v_next = 'retry' THEN v_now + make_interval(secs => p_delay) ELSE eligible_at END
    WHERE job_id = p_job;
    UPDATE ldc_ops.transactional_outbox
    SET state = CASE WHEN v_next = 'retry' THEN 'pending' ELSE v_next END
    WHERE intent_id = v_job.intent_id;

    IF v_delivery IS NOT NULL AND v_next <> 'retry' THEN
        IF v_next = 'succeeded' THEN
            INSERT INTO ldc_ops.delivery_deduplication(receipt_id, delivery_id, dispatch_key, outcome)
            VALUES (gen_random_uuid(), v_delivery, 'comms:' || v_delivery::text, 'delivered')
            ON CONFLICT (dispatch_key) DO NOTHING;
        END IF;
        UPDATE ldc_comms.notification_delivery
        SET delivery_outcome = CASE WHEN v_next = 'succeeded' THEN 'delivered' ELSE v_next END,
            submitted_at = CASE WHEN v_next = 'succeeded' THEN v_now ELSE submitted_at END,
            outcome_time = v_now
        WHERE notification_delivery_id = v_delivery;
        PERFORM ldc_comms_api.refresh_reminder_outcome(v_delivery);
    END IF;
    RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.preference_command(jsonb, text, jsonb, uuid),
    ldc_comms_api.notification_command(jsonb, text, jsonb, uuid),
    ldc_comms_api.stage_producer_notice(jsonb, jsonb, uuid)
TO ldc_app_runtime;

GRANT EXECUTE ON FUNCTION
    ldc_comms_api.prepare_comms_delivery(uuid, uuid),
    ldc_comms_api.finish_job(uuid, uuid, text, integer)
TO ldc_worker_runtime;
RESET ROLE;
