"""PostgreSQL integration tests for FR-COM-008 and FR-COM-009 (AT-COM-008..009)."""

from uuid import uuid4

import pytest

from app.modules.communications.worker import CommsWorker

pytestmark = pytest.mark.postgres

STAFF_RW = 504  # dedicated WP-C fixture subject with inbox.read + inbox.reply
STAFF_RO = 506  # dedicated WP-C fixture subject with inbox.read only


async def test_at_com_008_and_009_inquiry_independent_progress_and_manual_review(api, comms_worker_db):
    # Anonymous submission succeeds and returns ONLY opaque reference.
    idem = f"inq-{uuid4()}"
    payload = {
        "idempotency_key": idem,
        "name": "Visitor One",
        "reply_address": "visitor1@example.invalid",
        "subject": "Same subject",
        "message": "First inquiry message",
        "consent": True,
    }
    res1 = await api("POST", "contact-inquiries", json=payload)
    assert res1.status_code == 201, res1.text
    body1 = res1.json()
    assert set(body1.keys()) == {"reference", "status", "replayed"} and body1["replayed"] is False
    conv1 = body1["reference"]

    # Idempotent replay returns same conversation reference.
    res_dup = await api("POST", "contact-inquiries", json=payload)
    assert (
        res_dup.status_code == 201
        and res_dup.json()["reference"] == conv1
        and res_dup.json()["replayed"] is True
    )

    # Second visitor with SAME subject MUST create a separate conversation (D033).
    res2 = await api(
        "POST",
        "contact-inquiries",
        json={**payload, "idempotency_key": f"inq-{uuid4()}", "reply_address": "visitor2@example.invalid"},
    )
    assert res2.status_code == 201 and res2.json()["reference"] != conv1
    conv2 = res2.json()["reference"]

    # Anonymous cannot list staff conversations.
    assert (await api("GET", "staff/contact-conversations")).status_code == 401

    detail1 = (await api("GET", f"staff/contact-conversations/{conv1}", STAFF_RW)).json()
    detail2 = (await api("GET", f"staff/contact-conversations/{conv2}", STAFF_RW)).json()
    item1 = detail1["items"][0]["item_id"]
    item2 = detail2["items"][0]["item_id"]

    # Cross-thread read progress pointer MUST be rejected (LC-RC39).
    bad_ptr = await api(
        "POST", f"staff/contact-conversations/{conv1}/reads", STAFF_RW, json={"last_read_item_id": item2}
    )
    assert bad_ptr.status_code == 422

    # Independent per-staff read progress: STAFF_RW marks conv1 read; STAFF_RO still sees unread.
    mark_res = await api(
        "POST", f"staff/contact-conversations/{conv1}/reads", STAFF_RW, json={"last_read_item_id": item1}
    )
    assert mark_res.status_code == 200
    list_rw = (await api("GET", "staff/contact-conversations", STAFF_RW)).json()["items"]
    list_ro = (await api("GET", "staff/contact-conversations", STAFF_RO)).json()["items"]
    assert next(c for c in list_rw if c["conversation_id"] == conv1)["my_unread_count"] == 0
    assert next(c for c in list_ro if c["conversation_id"] == conv1)["my_unread_count"] == 1

    # Read-only staff CANNOT reply.
    denied_reply = await api(
        "POST",
        f"staff/contact-conversations/{conv1}/replies",
        STAFF_RO,
        json={"idempotency_key": str(uuid4()), "message": "Denied"},
    )
    assert denied_reply.status_code == 403

    # STAFF_RW replies -> queued synthetic outbound attempt -> worker delivers in memory only.
    rep = await api(
        "POST",
        f"staff/contact-conversations/{conv1}/replies",
        STAFF_RW,
        json={"idempotency_key": str(uuid4()), "message": "Thank you for contacting LDC."},
    )
    assert rep.status_code == 200, rep.text
    worker = CommsWorker(comms_worker_db)
    step = await worker.step()
    assert step is not None and step.kind == "comms.reply.synthetic.v1" and step.result == "succeeded"

    # Inbound with NO trusted reply reference -> routed to pending_manual_review (never merged by subject).
    amb = await api(
        "POST",
        "staff/contact-conversations/inbound-evidence",
        STAFF_RW,
        json={
            "provider_namespace": "synthetic.capture.invalid",
            "external_message_ref": f"ext-{uuid4()}",
            "correlation_evidence": "missing_in_reply_to",
            "message": "Ambiguous follow-up",
        },
    )
    assert amb.status_code == 200 and amb.json()["outcome"] == "pending_manual_review"
    attempt_id = amb.json()["attempt_id"]

    # Manual review lists it and STAFF_RW attaches it to conv1.
    reviews = (await api("GET", "staff/contact-conversations/manual-reviews", STAFF_RW)).json()
    assert any(r["attempt_id"] == attempt_id for r in reviews)
    resolved = await api(
        "POST",
        f"staff/contact-conversations/manual-reviews/{attempt_id}/resolve",
        STAFF_RW,
        json={"resolution": "attach", "conversation_id": conv1, "message": "Verified follow-up"},
    )
    assert resolved.status_code == 200 and resolved.json()["outcome"] == "resolved_manual"
