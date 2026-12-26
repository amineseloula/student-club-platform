/**
 * Package D API client: CMS, localized releases, partners, galleries, consent, media, and profile image.
 */

export class ContentApiError extends Error {
  constructor(code, status, message) {
    super(message || code);
    this.code = code;
    this.status = status;
  }
}

export function resolveLocaleOrder(requested = 'en') {
  const seen = new Set();
  const order = [];
  for (const lang of [requested || 'en', 'en', 'fr', 'ar']) {
    if (['en', 'fr', 'ar'].includes(lang) && !seen.has(lang)) {
      seen.add(lang);
      order.push(lang);
    }
  }
  return order;
}

export function directionForLanguage(language) {
  return language === 'ar' ? 'rtl' : 'ltr';
}

export function createContentApi({ baseUrl = '', getToken = null, fetcher = globalThis.fetch } = {}) {
  const request = async (path, { method = 'GET', body, authRequired = false, signal } = {}) => {
    const headers = {};
    if (body !== undefined) {
      headers['Content-Type'] = 'application/json';
    }
    if (getToken) {
      const token = await getToken();
      if (token) {
        headers.Authorization = `Bearer ${token}`;
      } else if (authRequired) {
        throw new ContentApiError('unauthenticated', 401, 'Authentication required.');
      }
    } else if (authRequired) {
      throw new ContentApiError('unauthenticated', 401, 'Authentication required.');
    }

    let response;
    try {
      response = await fetcher(`${baseUrl}/api/v1${path}`, {
        method,
        headers,
        body: body !== undefined ? JSON.stringify(body) : undefined,
        cache: 'no-store',
        signal,
      });
    } catch (err) {
      if (err.name === 'AbortError') throw err;
      throw new ContentApiError('unavailable', 503, 'Content service is unavailable.');
    }

    if (!response.ok) {
      const payload = await response.json().catch(() => null);
      throw new ContentApiError(
        payload?.error?.code || 'request_failed',
        response.status,
        payload?.error?.message || 'Request failed.',
      );
    }
    return response.json();
  };

  return {
    // Public reads
    getPublicContent: (slug, language = 'en', signal) =>
      request(`/content/${encodeURIComponent(slug)}?language=${encodeURIComponent(language)}`, { signal }),
    getPublicPartners: (signal) => request('/partners', { signal }),
    getPublicLeadership: (signal) => request('/content/leadership', { signal }),
    getAlbum: (releaseId, signal) => request(`/albums/${encodeURIComponent(releaseId)}`, { signal }),

    // Editorial CMS & Releases
    upsertContentItem: (payload) =>
      request('/content/items', { method: 'POST', body: payload, authRequired: true }),
    addRevision: (contentItemId, payload) =>
      request(`/content/${encodeURIComponent(contentItemId)}/revisions`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    listRevisions: (contentItemId, signal) =>
      request(`/content/${encodeURIComponent(contentItemId)}/revisions`, { authRequired: true, signal }),
    restoreRevision: (revisionId, payload) =>
      request(`/content/revisions/${encodeURIComponent(revisionId)}/restorations`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    createRelease: (contentItemId, payload) =>
      request(`/content/${encodeURIComponent(contentItemId)}/releases`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    previewRelease: (releaseId, signal) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/preview`, { authRequired: true, signal }),
    scheduleRelease: (releaseId, scheduledFor) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/schedule`, {
        method: 'POST',
        body: { scheduled_for: scheduledFor },
        authRequired: true,
      }),
    approveSchedule: (releaseId) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/schedule-approvals`, {
        method: 'POST',
        authRequired: true,
      }),
    publishRelease: (releaseId) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/publish`, {
        method: 'POST',
        authRequired: true,
      }),
    archiveRelease: (releaseId) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/archive`, {
        method: 'POST',
        authRequired: true,
      }),
    upsertPartner: (payload) =>
      request('/partners', { method: 'POST', body: payload, authRequired: true }),
    upsertSponsorship: (partnerId, payload) =>
      request(`/partners/${encodeURIComponent(partnerId)}/sponsorships`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),

    // Galleries, Media & Consent
    setAlbumPlacements: (releaseId, placements) =>
      request(`/albums/${encodeURIComponent(releaseId)}/placements`, {
        method: 'PUT',
        body: { placements },
        authRequired: true,
      }),
    grantAlbumAccess: (releaseId, payload) =>
      request(`/albums/${encodeURIComponent(releaseId)}/access-grants`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    revokeAlbumAccess: (grantId) =>
      request(`/albums/access-grants/${encodeURIComponent(grantId)}/revocations`, {
        method: 'POST',
        authRequired: true,
      }),
    uploadMediaAsset: (payload) =>
      request('/media-assets', { method: 'POST', body: payload, authRequired: true }),
    recordMediaScan: (assetId, scanStatus, reason = null) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/scans`, {
        method: 'POST',
        body: { scan_status: scanStatus, reason },
        authRequired: true,
      }),
    releaseMediaAsset: (assetId, approvalRef) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/releases`, {
        method: 'POST',
        body: { approval_ref: approvalRef },
        authRequired: true,
      }),
    requestMediaAccess: (assetId, purpose, ttlSeconds = 30) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/access-requests`, {
        method: 'POST',
        body: { purpose, ttl_seconds: ttlSeconds },
        authRequired: true,
      }),
    softDeleteMediaAsset: (assetId) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/soft-deletes`, {
        method: 'POST',
        authRequired: true,
      }),
    cleanupMediaAsset: (assetId, retentionAllows = false) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/cleanup`, {
        method: 'POST',
        body: { retention_allows: retentionAllows },
        authRequired: true,
      }),
    upsertMediaSubject: (payload) =>
      request('/media-subjects', { method: 'POST', body: payload, authRequired: true }),
    createDepiction: (assetId, payload) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/depictions`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    grantConsent: (payload) =>
      request('/media-consents', { method: 'POST', body: payload, authRequired: true }),
    withdrawConsent: (grantId, payload) =>
      request(`/media-consents/${encodeURIComponent(grantId)}/withdrawals`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),
    listPublicationReviews: (disposition = null, signal) =>
      request(
        `/publication-reviews${disposition ? `?disposition=${encodeURIComponent(disposition)}` : ''}`,
        { authRequired: true, signal },
      ),
    resolvePublicationReview: (reviewId, payload) =>
      request(`/publication-reviews/${encodeURIComponent(reviewId)}/resolutions`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      }),

    // Profile Image & Cross-Module Contract
    getMyProfileImage: (signal) =>
      request('/me/profile-image', { authRequired: true, signal }),
    setMyProfileImage: (payload) =>
      request('/me/profile-image', { method: 'PUT', body: payload, authRequired: true }),
    checkAssetReference: (assetId, expectedPurpose) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/reference-checks`, {
        method: 'POST',
        body: { expected_purpose: expectedPurpose },
        authRequired: true,
      }),
  };
}
