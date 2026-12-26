import { request } from "./client.js";

function idempotencyKey() {
  if (typeof crypto !== "undefined" && crypto.randomUUID) return crypto.randomUUID();
  return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === "x" ? r : (r & 0x3) | 0x8).toString(16);
  });
}

export const communicationsApi = {
  newKey: idempotencyKey,

  // Public & authorized feed (FR-COM-003)
  listAnnouncements: (params) => request("/v1/announcements", { params }),
  getAnnouncement: (editionId, locale = "en") =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}`, { params: { locale } }),
  checkAttachment: (editionId, assetId) =>
    request(
      `/v1/announcements/${encodeURIComponent(editionId)}/attachments/${encodeURIComponent(assetId)}`
    ),
  setAnnouncementRead: (editionId, read = true) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/reads`, {
      method: "POST",
      body: { read },
    }),

  // Staff announcement lifecycle (FR-COM-001, FR-COM-002)
  listStaffAnnouncements: (params) => request("/v1/staff/announcements", { params }),
  getStaffAnnouncement: (editionId) =>
    request(`/v1/staff/announcements/${encodeURIComponent(editionId)}`),
  createAnnouncement: (body) =>
    request("/v1/announcements", {
      method: "POST",
      body: { idempotency_key: idempotencyKey(), ...body },
    }),
  reviseAnnouncement: (editionId, body) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}`, {
      method: "PATCH",
      body,
    }),
  copyAnnouncement: (editionId, editorialTitle) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/copies`, {
      method: "POST",
      body: editorialTitle ? { editorial_title: editorialTitle } : {},
    }),
  pinAnnouncement: (editionId, pinned) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/pin`, {
      method: "POST",
      body: { pinned },
    }),
  archiveAnnouncement: (editionId) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/archive`, {
      method: "POST",
    }),
  scheduleAnnouncement: (editionId, scheduledFor) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/schedule-approvals`, {
      method: "POST",
      body: { idempotency_key: idempotencyKey(), scheduled_for: scheduledFor },
    }),
  publishAnnouncement: (editionId) =>
    request(`/v1/announcements/${encodeURIComponent(editionId)}/releases`, {
      method: "POST",
      body: { idempotency_key: idempotencyKey() },
    }),

  // Notification inbox & preferences (FR-COM-004, FR-COM-005)
  listNotifications: (params) => request("/v1/me/notifications", { params }),
  setNotificationRead: (notificationId, read = true) =>
    request(`/v1/me/notifications/${encodeURIComponent(notificationId)}/reads`, {
      method: "POST",
      body: { read },
    }),
  markAllNotificationsRead: () =>
    request("/v1/me/notifications/read-all", { method: "POST" }),
  getPreferences: () => request("/v1/me/notification-preferences"),
  putPreferences: (preferences) =>
    request("/v1/me/notification-preferences", {
      method: "PUT",
      body: { preferences },
    }),

  // Public contact inquiry (FR-COM-008)
  submitContactInquiry: (body) =>
    request("/v1/contact-inquiries", {
      method: "POST",
      body,
    }),

  // Staff inbox & correspondence (FR-COM-009)
  listConversations: (params) => request("/v1/staff/contact-conversations", { params }),
  getConversation: (conversationId) =>
    request(`/v1/staff/contact-conversations/${encodeURIComponent(conversationId)}`),
  markConversationRead: (conversationId, lastReadItemId) =>
    request(`/v1/staff/contact-conversations/${encodeURIComponent(conversationId)}/reads`, {
      method: "POST",
      body: { last_read_item_id: lastReadItemId },
    }),
  updateConversationStatus: (conversationId, handlingStage, expectedStage) =>
    request(`/v1/staff/contact-conversations/${encodeURIComponent(conversationId)}/status`, {
      method: "PATCH",
      body: expectedStage
        ? { handling_stage: handlingStage, expected_stage: expectedStage }
        : { handling_stage: handlingStage },
    }),
  replyConversation: (conversationId, message, expectedStage) =>
    request(`/v1/staff/contact-conversations/${encodeURIComponent(conversationId)}/replies`, {
      method: "POST",
      body: {
        idempotency_key: idempotencyKey(),
        message,
        ...(expectedStage ? { expected_stage: expectedStage } : {}),
      },
    }),
  listManualReviews: () => request("/v1/staff/contact-conversations/manual-reviews"),
  resolveManualReview: (attemptId, body) =>
    request(`/v1/staff/contact-conversations/manual-reviews/${encodeURIComponent(attemptId)}/resolve`, {
      method: "POST",
      body,
    }),
};
