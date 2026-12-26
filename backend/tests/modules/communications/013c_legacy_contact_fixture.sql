INSERT INTO ldc_comms.contact_conversation (
    contact_conversation_id, opened_at, subject, contact_name, reply_address, handling_stage, consent_indication
) VALUES (
    '00000000-0000-4000-8000-000000092001', now(), 'Historical inquiry',
    'Historical fixture visitor', 'historical@example.invalid', 'new', true
);
INSERT INTO ldc_comms.correspondence_item (
    correspondence_item_id, direction, message, recorded_at, message_order, conversation_id
) VALUES (
    '00000000-0000-4000-8000-000000092002', 'inbound', 'Original historical message',
    now(), 1, '00000000-0000-4000-8000-000000092001'
);

-- Two retries may legitimately share a provider message identifier.
INSERT INTO ldc_comms.correspondence_attempt
    (correspondence_attempt_id, correspondence_item_id, attempt_time, direction, outcome,
     provider_namespace, external_message_ref)
SELECT gen_random_uuid(), '00000000-0000-4000-8000-000000092002',
       now() + seq * interval '1 second', 'outbound', outcome, 'legacy.fixture.invalid', 'same-message'
FROM unnest(ARRAY['transient','sent','delivered']) WITH ORDINALITY attempts(outcome, seq);
