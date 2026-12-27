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

export function createContentApi({ transport = null, baseUrl = '', getToken = null, fetcher = globalThis.fetch } = {}) {
  const pending = new Map();
  const send = async (path, { method = 'GET', body, authRequired = false, signal, blob = false }, requestKey) => {
    if (transport) {
      return transport(path, { method, body, signal, blob, public: !authRequired, requestKey });
    }
    const headers = {};
    if (requestKey) headers['Idempotency-Key'] = requestKey;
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
    return blob ? response.blob() : response.json();
  };
  async function request(path, options = {}) {
    if (!options.method || options.method === 'GET') return send(path, options);
    const fingerprint = JSON.stringify([options.method, path, options.body]);
    const key = pending.get(fingerprint) || crypto.randomUUID();
    pending.set(fingerprint, key);
    try {
      const result = await send(path, options, key);
      pending.delete(fingerprint);
      return result;
    } catch (error) {
      if (error.status && error.status < 500) pending.delete(fingerprint);
      throw error;
    }
  }

  return {
    workspace: (signal) => request('/content-workspace', { authRequired: true, signal }),
    async catalog(kind, language, signal) {
      const items = [];
      const query = new URLSearchParams({ kind, language, limit: '50' });
      for (;;) {
        const page = await request('/content-catalog?' + query, { signal });
        items.push(...page.items);
        if (!page.next_id) return items;
        if (!page.next_before || page.next_id === query.get('before_id')) {
          throw new ContentApiError('invalid_cursor', 503);
        }
        query.set('before', page.next_before);
        query.set('before_id', page.next_id);
      }
    },
    releaseMedia: (release, asset, signed, signal) => request('/releases/' + release + '/media/' + asset, { blob: true, authRequired: signed, signal }),
    redeem: (handle, signal) => request('/media-handles/' + encodeURIComponent(handle), { blob: true, authRequired: true, signal }),
    removeProfileImage: (id) => request('/me/profile-image?expected_assignment_id=' + encodeURIComponent(id), { method: 'DELETE', authRequired: true }),
    // Public reads
    getPublicContent: (slug, language = 'en', signal) =>
      request(`/content/by-slug/${encodeURIComponent(slug)}?language=${encodeURIComponent(language)}`, { signal }),
    getPublicPartners: (signal, language='en') => request('/partners?language='+encodeURIComponent(language), { signal }),
    getPublicLeadership: (signal) => request('/content/leadership', { signal }),
    myAlbums: (language,signal) => request('/my-albums?language='+language,{authRequired:true,signal}),
    getAlbum: (releaseId, signal, signed = false, language='en') => request(`/albums/${encodeURIComponent(releaseId)}?language=${language}`, { signal, authRequired: signed }),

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
    approveSchedule: (releaseId, expectedGeneration) =>
      request(`/content/releases/${encodeURIComponent(releaseId)}/schedule-approvals`, {
        body: { expected_generation: expectedGeneration },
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
    setAlbumPlacements: (releaseId, placements, version) =>
      request(`/albums/${encodeURIComponent(releaseId)}/placements`, {
        method: 'PUT',
        body: { placements, expected_version: version },
        authRequired: true,
      }),
    removeAlbumPlacements: (releaseId, ids, version) =>
      request(`/albums/${encodeURIComponent(releaseId)}/placements`, {
        method: 'PUT',
        body: { remove_placement_ids: ids, expected_version: version },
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
    requestMediaAccess: (assetId, purpose, ttlSeconds = 30, parentId = null) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/access-requests`, {
        method: 'POST',
        body: { purpose, ttl_seconds: ttlSeconds, parent_id: parentId },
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
    myConsents: signal => request('/me/media-consents',{authRequired:true,signal}),
    profileAssets: (signal) => request('/me/profile-image/assets', {authRequired:true,signal}),
    getMyProfileImage: (signal) =>
      request('/me/profile-image', { authRequired: true, signal }),
    setMyProfileImage: (payload) =>
      request('/me/profile-image', { method: 'PUT', body: payload, authRequired: true }),
    checkAssetReference: (assetId, expectedPurpose, releaseId = null) =>
      request(`/media-assets/${encodeURIComponent(assetId)}/reference-checks`, {
        method: 'POST',
        body: { expected_purpose: expectedPurpose, release_id: releaseId },
        authRequired: true,
      }),
  };
}

export const contentScopes = [
  ['content.edit', 'write', 'content'], ['content.publish', 'publish', 'content'],
  ['media.manage', 'write', 'media'], ['consent.manage', 'write', 'consent'],
];

export async function uploadSelected(api, file, purpose, classification = 'private') {
  if (!file || file.size > (purpose === 'profile' ? 2 : 5) * 1024 * 1024) throw new Error('Invalid file size');
  const encoded = await new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('File unavailable'));
    reader.onload = () => resolve(reader.result.split(',')[1]);
    reader.readAsDataURL(file);
  });
  return api.uploadMediaAsset({ purpose, classification, declared_mime: file.type,
    media_kind: file.type === 'application/pdf' ? 'document' : 'image', content_base64: encoded });
}
