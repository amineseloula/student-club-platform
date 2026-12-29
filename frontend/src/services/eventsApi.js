/**
 * Package B API client: Events, reservations, attendance, feedback, and certificates.
 */

export class EventsApiError extends Error {
  constructor(code, status, message) {
    super(message || code);
    this.code = code;
    this.status = status;
  }
}

export function createEventsApi({
  baseUrl = '',
  getToken = async () => {
    const { authService } = await import('./authService.js');
    return authService.token();
  },
  fetcher = globalThis.fetch,
} = {}) {
  const send = async (path, { method = 'GET', body, authRequired = false, signal } = {}) => {
    const headers = {};
    if (body !== undefined) {
      headers['Content-Type'] = 'application/json';
    }
    if (getToken) {
      const token = await getToken();
      if (token) {
        headers.Authorization = `Bearer ${token}`;
      } else if (authRequired) {
        throw new EventsApiError('unauthorized', 401, 'Authentication required.');
      }
    } else if (authRequired) {
      throw new EventsApiError('unauthorized', 401, 'Authentication required.');
    }

    const response = await fetcher(`${baseUrl}/api/v1${path}`, {
      method,
      headers,
      body: body !== undefined ? JSON.stringify(body) : undefined,
      cache: 'no-store',
      signal,
    });

    const data = await response.json().catch(() => null);
    if (!response.ok) {
      const err = data?.error;
      throw new EventsApiError(
        err?.code || 'request_failed',
        response.status,
        err?.message || `Request failed with status ${response.status}`
      );
    }
    return data;
  };

  return {
    listPublicEvents(params = {}, options = {}) {
      const qs = new URLSearchParams();
      if (params.language) qs.set('language', params.language);
      if (params.categoryId) qs.set('category_id', params.categoryId);
      if (params.window) qs.set('window', params.window);
      if (params.limit) qs.set('limit', String(params.limit));
      const suffix = qs.toString() ? `?${qs.toString()}` : '';
      return send(`/events${suffix}`, options);
    },

    getPublicEvent(eventId, language = 'en', options = {}) {
      return send(`/events/${eventId}?language=${encodeURIComponent(language)}`, options);
    },

    listStaffEvents(language = 'en', options = {}) {
      return send(`/events/staff?language=${encodeURIComponent(language)}`, {
        ...options,
        authRequired: true,
      });
    },

    createEvent(payload) {
      return send('/events', { method: 'POST', body: payload, authRequired: true });
    },

    upsertTranslation(eventId, payload) {
      return send(`/events/${eventId}/translations`, { method: 'PUT', body: payload, authRequired: true });
    },

    upsertSchedule(eventId, payload) {
      return send(`/events/${eventId}/schedule`, { method: 'PUT', body: payload, authRequired: true });
    },

    upsertPolicy(eventId, payload) {
      return send(`/events/${eventId}/policy`, { method: 'PUT', body: payload, authRequired: true });
    },

    publishEvent(eventId, payload = {}) {
      return send(`/events/${eventId}/publications`, { method: 'POST', body: payload, authRequired: true });
    },

    cancelEvent(eventId, reason) {
      return send(`/events/${eventId}/cancellations`, {
        method: 'POST',
        body: { reason },
        authRequired: true,
      });
    },

    registerForEvent(eventId, payload = {}) {
      return send(`/events/${eventId}/registrations`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      });
    },

    myRegistrations(language = 'en', options = {}) {
      return send(`/me/event-registrations?language=${encodeURIComponent(language)}`, {
        ...options,
        authRequired: true,
      });
    },

    confirmRegistration(registrationId, payload = {}) {
      return send(`/event-registrations/${registrationId}/confirmations`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      });
    },

    cancelRegistration(registrationId, reason) {
      return send(`/event-registrations/${registrationId}/cancellations`, {
        method: 'POST',
        body: reason ? { reason } : {},
        authRequired: true,
      });
    },

    myTicket(registrationId) {
      return send(`/event-registrations/${registrationId}/ticket`, { authRequired: true });
    },

    listAttendees(eventId) {
      return send(`/events/${eventId}/attendees`, { authRequired: true });
    },

    recordAttendance(eventId, payload) {
      return send(`/events/${eventId}/attendance`, { method: 'POST', body: payload, authRequired: true });
    },

    correctAttendance(eventId, payload) {
      return send(`/events/${eventId}/attendance/corrections`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      });
    },

    submitFeedback(eventId, payload) {
      return send(`/events/${eventId}/feedback`, { method: 'POST', body: payload, authRequired: true });
    },

    myCertificate(registrationId) {
      return send(`/event-registrations/${registrationId}/certificate`, { authRequired: true });
    },

    issueCertificate(eventId, payload) {
      return send(`/events/${eventId}/certificates`, { method: 'POST', body: payload, authRequired: true });
    },

    updateCertificateStatus(certificateId, payload) {
      return send(`/event-certificates/${certificateId}/status`, {
        method: 'POST',
        body: payload,
        authRequired: true,
      });
    },
  };
}

export const eventsApi = createEventsApi();
