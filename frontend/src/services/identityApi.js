import { createPackageAApi, publicLeadership } from './packageAApi';

export class IdentityError extends Error {
  constructor(code, status) {
    super(code);
    this.code = code;
    this.status = status;
  }
}

export function createIdentityApi(auth, baseUrl = '', fetcher = globalThis.fetch, boundSubject = null) {
  const interpret = async (response, options) => {
    if (!response.ok) {
      const payload = await response.json().catch(() => null);
      throw new IdentityError(payload?.error?.code || 'unavailable', response.status);
    }
    return options.blob ? response.blob() : response.json();
  };
  const send = async (path, options, token) => {
    try {
      return await fetcher(`${baseUrl}/api/v1${path}`, {
        method: options.method || 'GET',
        signal: options.signal,
        cache: 'no-store',
        headers: {
          ...(options.requestKey && { 'Idempotency-Key': options.requestKey }),
          ...(token && { Authorization: `Bearer ${token}` }),
          ...(options.body && { 'Content-Type': 'application/json' }),
        },
        body: options.body ? JSON.stringify(options.body) : undefined,
      });
    } catch (error) {
      if (error.name === 'AbortError') throw error;
      throw new IdentityError('unavailable');
    }
  };
  const request = async (path, options = {}) => {
    if (options.public) return interpret(await send(path, options), options);
    if (!auth) throw new IdentityError('configuration');
    const { data, error } = await auth.getSession();
    if (error) throw new IdentityError(error.status >= 500 || error.status === 0 ? 'unavailable' : 'unauthenticated');
    const subject = options.subject || boundSubject;
    if (!data.session || (subject && subject !== data.session.user.id)) {
      throw new IdentityError('unauthenticated', 401);
    }

    const original = data.session.access_token;
    let response = await send(path, options, original);
    if (response.status === 401) {
      const current = await auth.getSession();
      const refreshed = current.data.session?.access_token !== original && current.data.session
        ? current : await auth.refreshSession();
      if (refreshed.error?.status >= 500 || refreshed.error?.status === 0) throw new IdentityError('unavailable');
      if (refreshed.data.session && refreshed.data.session.user.id === data.session.user.id) {
        response = await send(path, options, refreshed.data.session.access_token);
      }
    }
    return interpret(response, options);
  };

  return {
    forSubject: (subject) => createIdentityApi(auth, baseUrl, fetcher, subject),
    communications: request,
    content: request,
    packageA: (subject) => createPackageAApi((path, options) => {
      if (!subject) throw new IdentityError('unauthenticated', 401);
      return request(path, { ...options, subject });
    }),
    publicLeadership: (signal) => publicLeadership(baseUrl, signal),
    onboard: (subject, identifier) => request('/me/onboarding', {
      method: 'POST', subject, body: { institutional_identifier: identifier },
    }),
    account: (subject) => request('/me/account', { subject }),
    profile: (signal) => request('/me/profile', { signal }),
    updateProfile: (body) => request('/me/profile', { method: 'PATCH', body }),
    identifiers: (cursor = '', signal) => request(`/me/student-identifiers${cursor}`, { signal }),
    verificationHistory: (cursor = '', signal) => request(`/verification-requests${cursor}`, { signal }),
    verificationOptions: (language, signal) => request(`/verification-requests/options?language=${language}`, { signal }),
    submitVerification: (body) => request('/verification-requests', { method: 'POST', body }),
    withdrawVerification: (id) => request(`/verification-requests/${encodeURIComponent(id)}/withdrawals`, { method: 'POST' }),
    reviewQueue: (cursor = '', signal) => request(`/verification-requests/review-queue${cursor}`, { signal }),
    decideVerification: (id, body) => request(`/verification-requests/${encodeURIComponent(id)}/decisions`, { method: 'POST', body }),
  };
}

export function nextCursor(page) {
  if (!page.next_before || !page.next_id) return '';
  return `?${new URLSearchParams({ before: page.next_before, before_id: page.next_id })}`;
}
