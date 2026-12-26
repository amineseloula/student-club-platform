import assert from 'node:assert/strict';
import test from 'node:test';
import {
  ContentApiError,
  createContentApi,
  directionForLanguage,
  resolveLocaleOrder,
} from '../src/services/contentApi.js';

test('resolveLocaleOrder follows requested -> en -> fr -> ar without duplicates', () => {
  assert.deepEqual(resolveLocaleOrder('ar'), ['ar', 'en', 'fr']);
  assert.deepEqual(resolveLocaleOrder('en'), ['en', 'fr', 'ar']);
  assert.deepEqual(resolveLocaleOrder('fr'), ['fr', 'en', 'ar']);
  assert.deepEqual(resolveLocaleOrder('es'), ['en', 'fr', 'ar']);
});

test('directionForLanguage returns rtl for Arabic and ltr otherwise', () => {
  assert.equal(directionForLanguage('ar'), 'rtl');
  assert.equal(directionForLanguage('fr'), 'ltr');
  assert.equal(directionForLanguage('en'), 'ltr');
});

test('createContentApi requires auth token for protected calls and parses public content', async () => {
  const api = createContentApi({
    fetcher: async (url) => ({
      ok: true,
      json: async () => ({ url, language: 'ar', direction: 'rtl', title: 'اختبار' }),
    }),
  });
  const pub = await api.getPublicContent('about-ldc', 'ar');
  assert.equal(pub.direction, 'rtl');
  assert.equal(pub.url, '/api/v1/content/about-ldc?language=ar');

  await assert.rejects(() => api.setMyProfileImage({ media_asset_id: 'abc' }), ContentApiError);
});
