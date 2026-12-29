import assert from 'node:assert/strict';
import test from 'node:test';
import { createEventsApi, EventsApiError } from '../src/services/eventsApi.js';

test('eventsApi lists public events without auth and sends bearer token for registrations', async () => {
  const calls = [];
  const api = createEventsApi({
    getToken: async () => 'jwt-token',
    fetcher: async (url, init) => {
      calls.push({ url, init });
      return new Response(JSON.stringify({ items: [{ event_id: 'e1' }] }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      });
    },
  });

  const pub = await api.listPublicEvents({ language: 'fr', window: 'upcoming' });
  assert.equal(pub.items.length, 1);
  assert.equal(calls[0].url, '/api/v1/events?language=fr&window=upcoming');

  await api.registerForEvent('e1');
  assert.equal(calls[1].init.headers.Authorization, 'Bearer jwt-token');
  assert.equal(calls[1].init.method, 'POST');
});

test('eventsApi maps API error envelopes into EventsApiError', async () => {
  const api = createEventsApi({
    getToken: async () => 'jwt-token',
    fetcher: async () =>
      new Response(JSON.stringify({ error: { code: 'capacity_full', message: 'Full' } }), {
        status: 409,
        headers: { 'Content-Type': 'application/json' },
      }),
  });

  await assert.rejects(
    () => api.registerForEvent('e1'),
    (err) => err instanceof EventsApiError && err.status === 409 && err.code === 'capacity_full'
  );
});
