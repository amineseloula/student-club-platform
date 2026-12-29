-- Work Package B (040): Events owner, permissions, catalog, schedules, policies, and publication.
-- Implements FR-EVT-001..003, BR-EVT-001..002, D028 whole-event cancellation foundation.
SET LOCAL search_path = pg_catalog;

-- 1. Ensure event permissions exist in ldc_identity.permission.
INSERT INTO ldc_identity.permission (permission_designation, capability_name, permitted_operation, resource_scope)
VALUES
    ('events.author', 'Create and edit draft events, translations, schedules, and admission policies', 'write', 'events'),
    ('events.publish', 'Publish and archive events', 'publish', 'events'),
    ('events.cancel', 'Cancel whole events and authorize event-level refunds', 'write', 'events'),
    ('events.attendance', 'View event attendee rosters, redeem QR tickets, and record/correct attendance', 'write', 'events'),
    ('events.certificates', 'Issue, suspend, clear, revoke, and replace event certificates', 'write', 'events')
ON CONFLICT (permission_designation) DO NOTHING;

-- 2. Create login-less ldc_event_owner and ldc_event_api schema.
CREATE ROLE ldc_event_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_event_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_event_api AUTHORIZATION ldc_event_owner;

GRANT USAGE ON SCHEMA ldc_event, ldc_shared, ldc_identity, ldc_finance, ldc_content, ldc_ops TO ldc_event_owner;
GRANT USAGE ON DOMAIN ldc_shared.language_code, ldc_shared.money_dzd TO ldc_event_owner;

-- Least-privilege table access for ldc_event_owner on B01-B19.
GRANT SELECT, INSERT, UPDATE ON
    ldc_event.event,
    ldc_event.event_category,
    ldc_event.event_translation,
    ldc_event.event_schedule,
    ldc_event.itinerary_item,
    ldc_event.admission_policy,
    ldc_event.event_requirement,
    ldc_event.event_registration,
    ldc_event.seat_reservation,
    ldc_event.waitlist_entry,
    ldc_event.ticket,
    ldc_event.attendance_record,
    ldc_event.attendance_correction,
    ldc_event.event_feedback,
    ldc_event.event_certificate,
    ldc_event.feedback_eligibility_use,
    ldc_event.event_publication,
    ldc_event.event_publication_wording,
    ldc_event.certificate_status_event
TO ldc_event_owner;

GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_event_owner;
GRANT SELECT (person_id, account_standing) ON ldc_identity.person TO ldc_event_owner;
GRANT SELECT (student_identity_id, person_id, verification_standing) ON ldc_identity.student_identity TO ldc_event_owner;
GRANT SELECT (annual_membership_id, membership_identity_id, academic_year_id, membership_standing) ON ldc_identity.annual_membership TO ldc_event_owner;
GRANT SELECT (membership_identity_id, student_identity_id) ON ldc_identity.membership_identity TO ldc_event_owner;
GRANT SELECT (financial_obligation_id, event_registration_id, assessed_amount) ON ldc_finance.financial_obligation TO ldc_event_owner;
GRANT SELECT (payment_allocation_id, obligation_id, allocated_amount, allocation_standing) ON ldc_finance.payment_allocation TO ldc_event_owner;
GRANT SELECT (media_asset_id) ON ldc_content.media_asset TO ldc_event_owner;
GRANT SELECT, INSERT ON ldc_ops.outbox_event TO ldc_event_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_event.event',
        'ldc_event.event_category',
        'ldc_event.event_translation',
        'ldc_event.event_schedule',
        'ldc_event.itinerary_item',
        'ldc_event.admission_policy',
        'ldc_event.event_requirement',
        'ldc_event.event_registration',
        'ldc_event.seat_reservation',
        'ldc_event.waitlist_entry',
        'ldc_event.ticket',
        'ldc_event.attendance_record',
        'ldc_event.attendance_correction',
        'ldc_event.event_feedback',
        'ldc_event.event_certificate',
        'ldc_event.feedback_eligibility_use',
        'ldc_event.event_publication',
        'ldc_event.event_publication_wording',
        'ldc_event.certificate_status_event'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY event_api_select ON %s FOR SELECT TO ldc_event_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY event_api_insert ON %s FOR INSERT TO ldc_event_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY event_api_update ON %s FOR UPDATE TO ldc_event_owner USING (true) WITH CHECK (true)', tab);
    END LOOP;

    EXECUTE 'CREATE POLICY event_api_select_actor ON ldc_shared.historical_actor FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_person ON ldc_identity.person FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_student ON ldc_identity.student_identity FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_membership ON ldc_identity.annual_membership FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_mem_id ON ldc_identity.membership_identity FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_obligation ON ldc_finance.financial_obligation FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_alloc ON ldc_finance.payment_allocation FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_media ON ldc_content.media_asset FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_select_outbox ON ldc_ops.outbox_event FOR SELECT TO ldc_event_owner USING (true)';
    EXECUTE 'CREATE POLICY event_api_insert_outbox ON ldc_ops.outbox_event FOR INSERT TO ldc_event_owner WITH CHECK (true)';
END;
$policies$;

-- Reuse shared audit, idempotency, identity, and finance interfaces.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_event_owner;
GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text, text),
    ldc_service.completed_identity_request(text, uuid, uuid, jsonb),
    ldc_service.complete_identity_request(text, uuid, uuid, jsonb, uuid)
TO ldc_event_owner;
RESET ROLE;

SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_event_owner;
GRANT EXECUTE ON FUNCTION
    ldc_access.current_actor(text, uuid, text, bigint, text),
    ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text)
TO ldc_event_owner;
RESET ROLE;

SET LOCAL ROLE ldc_finance_owner;
GRANT USAGE ON SCHEMA ldc_finance_api TO ldc_event_owner;
GRANT EXECUTE ON FUNCTION
    ldc_finance_api.assess(uuid, jsonb, uuid),
    ldc_finance_api.coverage(jsonb),
    ldc_finance_api.open_refund_review(uuid, jsonb, uuid)
TO ldc_event_owner;
RESET ROLE;

-- 3. Guarded ldc_event_api schema functions.
SET LOCAL ROLE ldc_event_owner;
REVOKE ALL ON SCHEMA ldc_event_api FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA ldc_event_api TO ldc_app_runtime, ldc_worker_runtime;

CREATE FUNCTION ldc_event_api.parse_uuid(p_value text) RETURNS uuid
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_value ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN p_value::uuid END
$$;

CREATE FUNCTION ldc_event_api.parse_dzd(p_value text) RETURNS numeric
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_value ~ '^(0|[1-9][0-9]{0,17})([.][0-9]{1,2})?$' THEN p_value::numeric END
$$;

CREATE FUNCTION ldc_event_api.language_direction(p_lang text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_lang = 'ar' THEN 'rtl' ELSE 'ltr' END
$$;

CREATE FUNCTION ldc_event_api.has_permission(p_actor jsonb, p_perm text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT COALESCE((p_actor->>'student_verified')::boolean, false)
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(COALESCE(p_actor->'grants', '[]'::jsonb)) g
           WHERE g->>'permission' = p_perm
             AND g->>'scope' = split_part(p_perm, '.', 1)
             AND g->>'operation' = CASE WHEN p_perm = 'events.publish' THEN 'publish' ELSE 'write' END
       )
$$;

CREATE FUNCTION ldc_event_api.is_president(p_actor jsonb) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT COALESCE((p_actor->>'student_verified')::boolean, false)
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(COALESCE(p_actor->'grants', '[]'::jsonb)) g
           WHERE g->>'role' = 'president'
       )
$$;

CREATE FUNCTION ldc_event_api.resolve_verified_actor(p_identity jsonb, p_operation text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
BEGIN
    IF p_identity IS NULL OR NOT ldc_access.valid_identity_command(
        p_identity->>'issuer',
        ldc_event_api.parse_uuid(p_identity->>'subject'),
        p_identity->>'email',
        (p_identity->>'epoch')::bigint,
        p_identity->>'proof',
        p_operation,
        (p_identity->>'confirmed')::bigint,
        p_identity->>'aal',
        p_identity->>'assurance'
    ) THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'unauthorized';
    END IF;
    v_actor := ldc_access.current_actor(
        p_identity->>'issuer',
        ldc_event_api.parse_uuid(p_identity->>'subject'),
        p_identity->>'email',
        (p_identity->>'epoch')::bigint,
        p_identity->>'proof'
    );
    IF v_actor IS NULL OR ldc_event_api.parse_uuid(v_actor->>'person_id') IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;
    RETURN v_actor;
END;
$$;

CREATE FUNCTION ldc_event_api.ensure_historical_actor(p_person_id uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor_id uuid;
BEGIN
    SELECT h.historical_actor_id INTO v_actor_id
    FROM ldc_shared.historical_actor h
    WHERE h.person_id = p_person_id
    ORDER BY h.historical_actor_id
    LIMIT 1;
    IF v_actor_id IS NULL THEN
        PERFORM ldc_service.write_audit(
            p_person_id, 'events.actor_registered', 'person', p_person_id,
            gen_random_uuid(), 'first_events_use', 'signed_current_actor'
        );
        SELECT h.historical_actor_id INTO STRICT v_actor_id
        FROM ldc_shared.historical_actor h
        WHERE h.person_id = p_person_id
        ORDER BY h.historical_actor_id
        LIMIT 1;
    END IF;
    RETURN v_actor_id;
END;
$$;

CREATE FUNCTION ldc_event_api.emit_outbox(
    p_event_name text,
    p_resource_id uuid,
    p_correlation uuid,
    p_occurred_at timestamptz DEFAULT clock_timestamp()
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_effect_id uuid := gen_random_uuid();
    v_outbox_id uuid := gen_random_uuid();
BEGIN
    INSERT INTO ldc_ops.outbox_event (
        outbox_event_id, event_name, producer_module, payload,
        effect_key, correlation_id, created_at, delivery_standing
    ) VALUES (
        v_outbox_id,
        p_event_name,
        'events',
        jsonb_build_object(
            'version', 1,
            'kind', p_event_name,
            'producer', 'events',
            'effect_id', v_effect_id,
            'resource_id', p_resource_id,
            'occurred_at', p_occurred_at,
            'correlation_id', p_correlation
        ),
        p_event_name || ':' || p_resource_id::text || ':' || v_effect_id::text,
        p_correlation,
        p_occurred_at,
        'pending'
    );
    RETURN v_effect_id;
END;
$$;

CREATE FUNCTION ldc_event_api.pick_published_wording(p_publication_id uuid, p_lang text) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'language', t.language_code::text,
        'direction', ldc_event_api.language_direction(t.language_code::text),
        'title', t.title,
        'description', t.description,
        'wording_version', t.wording_version
    )
    FROM ldc_event.event_publication_wording pw
    JOIN ldc_event.event_translation t ON t.event_translation_id = pw.event_translation_id
    WHERE pw.event_publication_id = p_publication_id
    ORDER BY CASE t.language_code::text
        WHEN p_lang THEN 0
        WHEN 'en' THEN 1
        WHEN 'fr' THEN 2
        WHEN 'ar' THEN 3
        ELSE 4
    END
    LIMIT 1
$$;

CREATE FUNCTION ldc_event_api.pick_draft_wording(p_event_id uuid, p_lang text) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'language', t.language_code::text,
        'direction', ldc_event_api.language_direction(t.language_code::text),
        'title', t.title,
        'description', t.description,
        'wording_version', t.wording_version
    )
    FROM ldc_event.event_translation t
    WHERE t.event_id = p_event_id
    ORDER BY CASE t.language_code::text
        WHEN p_lang THEN 0
        WHEN 'en' THEN 1
        WHEN 'fr' THEN 2
        WHEN 'ar' THEN 3
        ELSE 4
    END, t.wording_version DESC
    LIMIT 1
$$;

-- Public discovery: only approved published/cancelled projections (FR-EVT-001).
CREATE FUNCTION ldc_event_api.public_events(
    p_language text DEFAULT 'en',
    p_category_id uuid DEFAULT NULL,
    p_window text DEFAULT 'all',
    p_limit integer DEFAULT 20,
    p_before timestamptz DEFAULT NULL,
    p_before_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    WITH base AS (
        SELECT
            e.event_id,
            e.publication_standing,
            e.published_at,
            e.cancelled_at,
            e.event_category_id,
            c.category_label,
            e.cover_asset_id,
            pub.event_publication_id,
            pub.released_at,
            es.event_schedule_id,
            es.start,
            es.finish,
            es.location,
            es.registration_opens,
            es.registration_closes,
            es.cancellation_cutoff,
            ap.admission_policy_id,
            ap.eligibility,
            ap.capacity_mode,
            ap.seat_limit,
            ap.waiting_enabled,
            ap.price::text AS price,
            ap.certificate_enabled,
            (SELECT count(*)::bigint FROM ldc_event.seat_reservation sr
             JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
             WHERE er.event_id = e.event_id AND sr.released_at IS NULL) AS reserved_seats,
            ldc_event_api.pick_published_wording(pub.event_publication_id, COALESCE(p_language, 'en')) AS wording
        FROM ldc_event.event e
        JOIN ldc_event.event_publication pub ON pub.event_publication_id = (
            SELECT p2.event_publication_id FROM ldc_event.event_publication p2
            JOIN ldc_event.event_schedule s2 ON s2.event_schedule_id = p2.event_schedule_id
            WHERE s2.event_id = e.event_id AND p2.superseded_at IS NULL
            ORDER BY p2.released_at DESC LIMIT 1
        )
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = pub.event_schedule_id
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = pub.admission_policy_id
        LEFT JOIN ldc_event.event_category c ON c.event_category_id = e.event_category_id
        WHERE e.publication_standing IN ('published', 'cancelled')
          AND (p_category_id IS NULL OR e.event_category_id = p_category_id)
          AND (
              COALESCE(p_window, 'all') = 'all'
              OR (p_window = 'upcoming' AND es.finish >= statement_timestamp())
              OR (p_window = 'past' AND es.finish < statement_timestamp())
          )
          AND (p_before IS NULL OR (es.start, e.event_id) < (p_before, p_before_id))
        ORDER BY es.start DESC, e.event_id DESC
        LIMIT LEAST(GREATEST(COALESCE(p_limit, 20), 1), 100)
    )
    SELECT jsonb_build_object(
        'items', COALESCE(jsonb_agg(jsonb_build_object(
            'event_id', b.event_id,
            'publication_id', b.event_publication_id,
            'standing', b.publication_standing,
            'published_at', b.published_at,
            'cancelled_at', b.cancelled_at,
            'category_id', b.event_category_id,
            'category_label', b.category_label,
            'cover_asset_id', b.cover_asset_id,
            'language', b.wording->>'language',
            'direction', b.wording->>'direction',
            'title', b.wording->>'title',
            'description', b.wording->>'description',
            'start', b.start,
            'finish', b.finish,
            'location', b.location,
            'registration_opens', b.registration_opens,
            'registration_closes', b.registration_closes,
            'cancellation_cutoff', b.cancellation_cutoff,
            'eligibility', b.eligibility,
            'capacity_mode', b.capacity_mode,
            'seat_limit', b.seat_limit,
            'reserved_seats', b.reserved_seats,
            'available_seats', CASE WHEN b.seat_limit IS NULL THEN NULL ELSE GREATEST(b.seat_limit - b.reserved_seats, 0) END,
            'waiting_enabled', b.waiting_enabled,
            'price', b.price,
            'certificate_enabled', b.certificate_enabled
        )), '[]'::jsonb)
    )
    FROM base b;
$$;

CREATE FUNCTION ldc_event_api.public_event_detail(p_event_id uuid, p_language text DEFAULT 'en') RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT CASE WHEN NOT EXISTS (
        SELECT 1 FROM ldc_event.event e
        WHERE e.event_id = p_event_id AND e.publication_standing IN ('published', 'cancelled')
    ) THEN '{"error":"not_found"}'::jsonb
    ELSE (
        SELECT jsonb_build_object(
            'event_id', e.event_id,
            'publication_id', pub.event_publication_id,
            'standing', e.publication_standing,
            'published_at', e.published_at,
            'cancelled_at', e.cancelled_at,
            'cancellation_reason', e.cancellation_reason,
            'category_id', e.event_category_id,
            'category_label', c.category_label,
            'cover_asset_id', e.cover_asset_id,
            'language', w->>'language',
            'direction', w->>'direction',
            'title', w->>'title',
            'description', w->>'description',
            'wording_version', (w->>'wording_version')::bigint,
            'schedule_id', es.event_schedule_id,
            'start', es.start,
            'finish', es.finish,
            'location', es.location,
            'registration_opens', es.registration_opens,
            'registration_closes', es.registration_closes,
            'cancellation_cutoff', es.cancellation_cutoff,
            'latest_admissible_payment', es.latest_admissible_payment,
            'promotion_window', es.promotion_window,
            'policy_id', ap.admission_policy_id,
            'eligibility', ap.eligibility,
            'capacity_mode', ap.capacity_mode,
            'seat_limit', ap.seat_limit,
            'reserved_seats', (
                SELECT count(*)::bigint FROM ldc_event.seat_reservation sr
                JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
                WHERE er.event_id = e.event_id AND sr.released_at IS NULL
            ),
            'waiting_enabled', ap.waiting_enabled,
            'price', ap.price::text,
            'certificate_enabled', ap.certificate_enabled,
            'cancellation_terms', ap.cancellation_terms,
            'reentry_permitted', ap.reentry_permitted,
            'itinerary', COALESCE((
                SELECT jsonb_agg(jsonb_build_object(
                    'position', ii.position,
                    'stage_description', ii.stage_description,
                    'meeting_place', ii.meeting_place,
                    'planned_time', ii.planned_time
                ) ORDER BY ii.position)
                FROM ldc_event.itinerary_item ii
                WHERE ii.event_schedule_id = es.event_schedule_id
            ), '[]'::jsonb),
            'requirements', COALESCE((
                SELECT jsonb_agg(jsonb_build_object(
                    'requirement_id', req.event_requirement_id,
                    'instruction', req.instruction,
                    'requirement_kind', req.requirement_kind
                ))
                FROM ldc_event.event_requirement req
                WHERE req.admission_policy_id = ap.admission_policy_id
            ), '[]'::jsonb)
        )
        FROM ldc_event.event e
        JOIN ldc_event.event_publication pub ON pub.event_publication_id = (
            SELECT p2.event_publication_id FROM ldc_event.event_publication p2
            JOIN ldc_event.event_schedule s2 ON s2.event_schedule_id = p2.event_schedule_id
            WHERE s2.event_id = e.event_id AND p2.superseded_at IS NULL
            ORDER BY p2.released_at DESC LIMIT 1
        )
        JOIN ldc_event.event_schedule es ON es.event_schedule_id = pub.event_schedule_id
        JOIN ldc_event.admission_policy ap ON ap.admission_policy_id = pub.admission_policy_id
        LEFT JOIN ldc_event.event_category c ON c.event_category_id = e.event_category_id
        CROSS JOIN LATERAL (SELECT ldc_event_api.pick_published_wording(pub.event_publication_id, COALESCE(p_language, 'en')) AS w) wd
        WHERE e.event_id = p_event_id
    ) END;
$$;

-- Scoped staff list/detail (requires events.author or events.publish or events.attendance).
CREATE FUNCTION ldc_event_api.staff_events(p_identity jsonb, p_language text DEFAULT 'en') RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb := ldc_event_api.resolve_verified_actor(p_identity, 'events.staff_list');
BEGIN
    IF NOT (
        ldc_event_api.has_permission(v_actor, 'events.author')
        OR ldc_event_api.has_permission(v_actor, 'events.publish')
        OR ldc_event_api.has_permission(v_actor, 'events.attendance')
        OR ldc_event_api.is_president(v_actor)
    ) THEN
        RETURN '{"error":"forbidden"}'::jsonb;
    END IF;
    RETURN (
        SELECT jsonb_build_object(
            'items', COALESCE(jsonb_agg(jsonb_build_object(
                'event_id', e.event_id,
                'standing', e.publication_standing,
                'published_at', e.published_at,
                'cancelled_at', e.cancelled_at,
                'category_id', e.event_category_id,
                'title', COALESCE(w->>'title', 'Untitled event'),
                'language', COALESCE(w->>'language', 'en'),
                'start', es.start,
                'finish', es.finish,
                'location', es.location,
                'capacity_mode', ap.capacity_mode,
                'seat_limit', ap.seat_limit,
                'price', ap.price::text,
                'reserved_seats', (
                    SELECT count(*)::bigint FROM ldc_event.seat_reservation sr
                    JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id
                    WHERE er.event_id = e.event_id AND sr.released_at IS NULL
                )
            ) ORDER BY COALESCE(es.start, e.published_at, statement_timestamp()) DESC, e.event_id DESC), '[]'::jsonb)
        )
        FROM ldc_event.event e
        LEFT JOIN LATERAL (
            SELECT s.* FROM ldc_event.event_schedule s WHERE s.event_id = e.event_id ORDER BY s.effective_from DESC LIMIT 1
        ) es ON true
        LEFT JOIN LATERAL (
            SELECT a.* FROM ldc_event.admission_policy a WHERE a.event_id = e.event_id ORDER BY a.effective_from DESC LIMIT 1
        ) ap ON true
        CROSS JOIN LATERAL (SELECT ldc_event_api.pick_draft_wording(e.event_id, COALESCE(p_language, 'en')) AS w) wd
    );
END;
$$;

-- Guarded catalog/draft/publish/archive command entrypoint.
CREATE FUNCTION ldc_event_api.catalog_command(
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
    v_now timestamptz := clock_timestamp();
    v_event_id uuid;
    v_category_id uuid;
    v_schedule_id uuid;
    v_policy_id uuid;
    v_pub_id uuid;
    v_lang ldc_shared.language_code;
    v_title text;
    v_desc text;
    v_version bigint;
    v_price numeric;
    v_seat_limit bigint;
    v_cap_mode text;
    v_elig text;
    v_start timestamptz;
    v_finish timestamptz;
    v_reg_opens timestamptz;
    v_reg_closes timestamptz;
    v_cancel_cutoff timestamptz;
    v_latest_pay timestamptz;
    v_promo_win bigint;
    v_trans_id uuid;
    v_item jsonb;
    v_pos bigint;
BEGIN
    v_actor := ldc_event_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_event_api.parse_uuid(v_actor->>'person_id');
    v_hist_actor := ldc_event_api.ensure_historical_actor(v_person_id);

    IF p_operation = 'events.create_category' THEN
        IF NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_title := NULLIF(btrim(p_body->>'category_label'), '');
        IF v_title IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;
        v_category_id := gen_random_uuid();
        INSERT INTO ldc_event.event_category (event_category_id, category_label)
        VALUES (v_category_id, v_title);
        PERFORM ldc_service.write_audit(v_person_id, 'events.category.created', 'event_category', v_category_id, p_correlation, v_title, 'authorized');
        RETURN jsonb_build_object('category_id', v_category_id, 'category_label', v_title);

    ELSIF p_operation = 'events.create_event' THEN
        IF NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := COALESCE(ldc_event_api.parse_uuid(p_body->>'event_id'), gen_random_uuid());
        v_category_id := ldc_event_api.parse_uuid(p_body->>'category_id');
        IF p_body->>'category_id' IS NOT NULL AND v_category_id IS NULL THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;
        INSERT INTO ldc_event.event (event_id, publication_standing, event_category_id, cover_asset_id)
        VALUES (v_event_id, 'draft', v_category_id, ldc_event_api.parse_uuid(p_body->>'cover_asset_id'));

        IF p_body ? 'title' THEN
            v_lang := COALESCE(NULLIF(p_body->>'language', ''), 'en')::ldc_shared.language_code;
            v_title := NULLIF(btrim(p_body->>'title'), '');
            IF v_title IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;
            INSERT INTO ldc_event.event_translation (
                event_translation_id, title, description, presentation_standing, event_id, language_code, wording_version
            ) VALUES (
                gen_random_uuid(), v_title, p_body->>'description', 'draft', v_event_id, v_lang, 1
            );
        END IF;

        PERFORM ldc_service.write_audit(v_person_id, 'events.event.created', 'event', v_event_id, p_correlation, 'draft', 'authorized');
        RETURN jsonb_build_object('event_id', v_event_id, 'standing', 'draft');

    ELSIF p_operation = 'events.upsert_translation' THEN
        IF NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        v_title := NULLIF(btrim(p_body->>'title'), '');
        IF v_event_id IS NULL OR v_title IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event_id) THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;
        v_lang := COALESCE(NULLIF(p_body->>'language', ''), 'en')::ldc_shared.language_code;
        SELECT COALESCE(max(wording_version), 0) + 1 INTO v_version
        FROM ldc_event.event_translation
        WHERE event_id = v_event_id AND language_code = v_lang;

        v_trans_id := gen_random_uuid();
        INSERT INTO ldc_event.event_translation (
            event_translation_id, title, description, presentation_standing, event_id, language_code, wording_version
        ) VALUES (
            v_trans_id, v_title, p_body->>'description', 'draft', v_event_id, v_lang, v_version
        );
        PERFORM ldc_service.write_audit(v_person_id, 'events.translation.saved', 'event_translation', v_trans_id, p_correlation, v_lang::text || ':v' || v_version::text, 'authorized');
        RETURN jsonb_build_object('translation_id', v_trans_id, 'event_id', v_event_id, 'language', v_lang::text, 'wording_version', v_version);

    ELSIF p_operation = 'events.upsert_schedule' THEN
        IF NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        IF v_event_id IS NULL OR NULLIF(btrim(p_body->>'location'), '') IS NULL THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event_id) THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;
        v_start := (p_body->>'start')::timestamptz;
        v_finish := (p_body->>'finish')::timestamptz;
        v_reg_opens := (p_body->>'registration_opens')::timestamptz;
        v_reg_closes := (p_body->>'registration_closes')::timestamptz;
        v_cancel_cutoff := (p_body->>'cancellation_cutoff')::timestamptz;
        v_latest_pay := (p_body->>'latest_admissible_payment')::timestamptz;
        v_promo_win := (p_body->>'promotion_window')::bigint;

        IF v_finish <= v_start OR v_reg_closes > v_start OR v_cancel_cutoff > v_start
           OR (v_reg_opens IS NOT NULL AND v_reg_opens >= v_reg_closes)
           OR (v_promo_win IS NOT NULL AND v_promo_win < 0) THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        v_schedule_id := gen_random_uuid();
        INSERT INTO ldc_event.event_schedule (
            event_schedule_id, effective_from, start, finish, location,
            registration_opens, registration_closes, cancellation_cutoff,
            payment_deadline_rule, latest_admissible_payment, promotion_window, event_id
        ) VALUES (
            v_schedule_id, v_now, v_start, v_finish, btrim(p_body->>'location'),
            v_reg_opens, v_reg_closes, v_cancel_cutoff,
            p_body->>'payment_deadline_rule', v_latest_pay, v_promo_win, v_event_id
        );

        IF jsonb_typeof(p_body->'itinerary') = 'array' THEN
            v_pos := 0;
            FOR v_item IN SELECT * FROM jsonb_array_elements(p_body->'itinerary') LOOP
                v_pos := v_pos + 1;
                INSERT INTO ldc_event.itinerary_item (
                    itinerary_item_id, position, stage_description, meeting_place, planned_time, event_schedule_id
                ) VALUES (
                    gen_random_uuid(),
                    COALESCE((v_item->>'position')::bigint, v_pos),
                    btrim(v_item->>'stage_description'),
                    v_item->>'meeting_place',
                    (v_item->>'planned_time')::timestamptz,
                    v_schedule_id
                );
            END LOOP;
        END IF;

        PERFORM ldc_service.write_audit(v_person_id, 'events.schedule.saved', 'event_schedule', v_schedule_id, p_correlation, 'effective', 'authorized');
        RETURN jsonb_build_object('schedule_id', v_schedule_id, 'event_id', v_event_id, 'effective_from', v_now);

    ELSIF p_operation = 'events.upsert_policy' THEN
        IF NOT ldc_event_api.has_permission(v_actor, 'events.author') THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        v_elig := p_body->>'eligibility';
        v_cap_mode := p_body->>'capacity_mode';
        v_seat_limit := (p_body->>'seat_limit')::bigint;
        v_price := ldc_event_api.parse_dzd(COALESCE(p_body->>'price', '0.00'));
        IF v_event_id IS NULL OR v_elig NOT IN ('verified_student', 'active_member', 'active_member_dues_satisfied')
           OR v_cap_mode NOT IN ('finite', 'unlimited')
           OR (v_cap_mode = 'finite' AND (v_seat_limit IS NULL OR v_seat_limit <= 0))
           OR (v_cap_mode = 'unlimited' AND v_seat_limit IS NOT NULL)
           OR v_price IS NULL THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event_id) THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;

        v_policy_id := gen_random_uuid();
        INSERT INTO ldc_event.admission_policy (
            admission_policy_id, effective_from, eligibility, capacity_mode, seat_limit,
            waiting_enabled, price, certificate_enabled, cancellation_terms, reentry_permitted, event_id
        ) VALUES (
            v_policy_id, v_now, v_elig, v_cap_mode, v_seat_limit,
            COALESCE((p_body->>'waiting_enabled')::boolean, true),
            v_price,
            COALESCE((p_body->>'certificate_enabled')::boolean, false),
            p_body->>'cancellation_terms',
            COALESCE((p_body->>'reentry_permitted')::boolean, true),
            v_event_id
        );

        IF jsonb_typeof(p_body->'requirements') = 'array' THEN
            FOR v_item IN SELECT * FROM jsonb_array_elements(p_body->'requirements') LOOP
                INSERT INTO ldc_event.event_requirement (
                    event_requirement_id, instruction, requirement_kind, admission_policy_id
                ) VALUES (
                    gen_random_uuid(),
                    btrim(v_item->>'instruction'),
                    COALESCE(NULLIF(v_item->>'requirement_kind', ''), 'prerequisite'),
                    v_policy_id
                );
            END LOOP;
        END IF;

        PERFORM ldc_service.write_audit(v_person_id, 'events.policy.saved', 'admission_policy', v_policy_id, p_correlation, v_elig, 'authorized');
        RETURN jsonb_build_object('policy_id', v_policy_id, 'event_id', v_event_id, 'effective_from', v_now);

    ELSIF p_operation = 'events.publish_event' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.publish') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        IF v_event_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;
        PERFORM pg_advisory_xact_lock(1401, hashtext(v_event_id::text));

        IF NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event_id AND publication_standing <> 'cancelled') THEN
            RETURN '{"error":"not_found"}'::jsonb;
        END IF;

        v_schedule_id := COALESCE(
            ldc_event_api.parse_uuid(p_body->>'schedule_id'),
            (SELECT s.event_schedule_id FROM ldc_event.event_schedule s WHERE s.event_id = v_event_id ORDER BY s.effective_from DESC LIMIT 1)
        );
        v_policy_id := COALESCE(
            ldc_event_api.parse_uuid(p_body->>'policy_id'),
            (SELECT a.admission_policy_id FROM ldc_event.admission_policy a WHERE a.event_id = v_event_id ORDER BY a.effective_from DESC LIMIT 1)
        );

        IF v_schedule_id IS NULL OR v_policy_id IS NULL
           OR NOT EXISTS (SELECT 1 FROM ldc_event.event_schedule WHERE event_schedule_id = v_schedule_id AND event_id = v_event_id)
           OR NOT EXISTS (SELECT 1 FROM ldc_event.admission_policy WHERE admission_policy_id = v_policy_id AND event_id = v_event_id)
           OR NOT EXISTS (SELECT 1 FROM ldc_event.event_translation WHERE event_id = v_event_id) THEN
            RETURN '{"error":"invalid_input"}'::jsonb;
        END IF;

        UPDATE ldc_event.event_publication ep
        SET superseded_at = v_now
        FROM ldc_event.event_schedule s
        WHERE ep.event_schedule_id = s.event_schedule_id
          AND s.event_id = v_event_id
          AND ep.superseded_at IS NULL;

        v_pub_id := gen_random_uuid();
        INSERT INTO ldc_event.event_publication (
            event_publication_id, event_schedule_id, admission_policy_id, publisher_actor_id, released_at
        ) VALUES (
            v_pub_id, v_schedule_id, v_policy_id, v_hist_actor, v_now
        );

        INSERT INTO ldc_event.event_publication_wording (event_publication_id, event_translation_id)
        SELECT DISTINCT ON (t.language_code) v_pub_id, t.event_translation_id
        FROM ldc_event.event_translation t
        WHERE t.event_id = v_event_id
        ORDER BY t.language_code, t.wording_version DESC;

        UPDATE ldc_event.event_translation t
        SET presentation_standing = 'published'
        FROM ldc_event.event_publication_wording pw
        WHERE pw.event_publication_id = v_pub_id AND pw.event_translation_id = t.event_translation_id;

        UPDATE ldc_event.event
        SET publication_standing = 'published',
            published_at = COALESCE(published_at, v_now),
            publisher_actor_id = v_hist_actor
        WHERE event_id = v_event_id;

        PERFORM ldc_service.write_audit(v_person_id, 'events.event.published', 'event_publication', v_pub_id, p_correlation, 'published', 'authorized');
        RETURN jsonb_build_object('publication_id', v_pub_id, 'event_id', v_event_id, 'standing', 'published', 'released_at', v_now);

    ELSIF p_operation = 'events.archive_event' THEN
        IF NOT (ldc_event_api.has_permission(v_actor, 'events.publish') OR ldc_event_api.is_president(v_actor)) THEN
            RETURN '{"error":"forbidden"}'::jsonb;
        END IF;
        v_event_id := ldc_event_api.parse_uuid(p_body->>'event_id');
        IF v_event_id IS NULL THEN RETURN '{"error":"invalid_input"}'::jsonb; END IF;
        UPDATE ldc_event.event SET publication_standing = 'archived' WHERE event_id = v_event_id;
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'::jsonb; END IF;
        PERFORM ldc_service.write_audit(v_person_id, 'events.event.archived', 'event', v_event_id, p_correlation, 'archived', 'authorized');
        RETURN jsonb_build_object('event_id', v_event_id, 'standing', 'archived');
    END IF;

    RETURN '{"error":"invalid_input"}'::jsonb;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_event_api.public_events(text, uuid, text, integer, timestamptz, uuid),
    ldc_event_api.public_event_detail(uuid, text),
    ldc_event_api.staff_events(jsonb, text),
    ldc_event_api.catalog_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;

RESET ROLE;
