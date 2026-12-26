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
