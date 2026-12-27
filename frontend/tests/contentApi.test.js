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
  assert.equal(pub.url, '/api/v1/content/by-slug/about-ldc?language=ar');

  await assert.rejects(() => api.setMyProfileImage({ media_asset_id: 'abc' }), ContentApiError);
});

test('a retry after a lost write response reuses its command key until acknowledged', async () => {
  const keys = [];
  const client = createContentApi({transport: async (_path, options) => {
    keys.push(options.requestKey);
    if (keys.length === 1) throw new TypeError('Lost response');
    return {content_item_id:'saved'};
  }});
  const item = {content_kind:'faq', slug:'fixture-faq'};
  await assert.rejects(client.upsertContentItem(item), TypeError);
  await client.upsertContentItem(item);
  await client.upsertContentItem(item);
  assert.ok(keys[0]);
  assert.equal(keys[1], keys[0]);
  assert.notEqual(keys[2], keys[1]);
});

test('catalog follows the shared cursor without losing filters or timezone', async () => {
  const calls = [];
  const client = createContentApi({transport: async path=>{
    calls.push(new URL(path,'https://fixture.invalid').searchParams);
    return calls.length===1
      ? {items:[{title:'first'}],next_before:'2026-06-01T08:00:00+01:00',next_id:'opaque'}
      : {items:[{title:'last'}],next_before:null,next_id:null};
  }});
  assert.deepEqual((await client.catalog('journal','ar')).map(row=>row.title),['first','last']);
  assert.equal(calls.length,2);
  assert.equal(calls[1].get('kind'),'journal');
  assert.equal(calls[1].get('language'),'ar');
  assert.equal(calls[1].get('before'),'2026-06-01T08:00:00+01:00');
  assert.equal(calls[1].get('before_id'),'opaque');
});

test('the reviewed generation is included in the approval command', async () => {
  const client = createContentApi({transport: async (path,options)=>({path,body:options.body})});
  assert.deepEqual(await client.approveSchedule('release','generation'),{
    path:'/content/releases/release/schedule-approvals',body:{expected_generation:'generation'},
  });
});

test('published removals send only selected IDs and the observed version, including retries', async () => {
  const calls = [];
  const api = createContentApi({ transport: async (path, options) => {
    calls.push({ path, ...options });
    if (calls.length === 1) throw new TypeError('Lost acknowledgement');
    return { updated: true };
  } });
  await assert.rejects(api.removeAlbumPlacements('live', ['selected'], 'before'), TypeError);
  await api.removeAlbumPlacements('live', ['selected'], 'before');
  await api.removeAlbumPlacements('live', ['selected'], 'after');
  assert.equal(calls[0].path, '/albums/live/placements');
  assert.equal(calls[0].method, 'PUT');
  assert.equal(calls[0].public, false);
  assert.deepEqual(calls[0].body, { remove_placement_ids: ['selected'], expected_version: 'before' });
  assert.deepEqual(calls[0], calls[1]);
  assert.notEqual(calls[1].requestKey, calls[2].requestKey);
});

test('draft saves keep the ordered placement payload separate from removals', async () => {
  const api = createContentApi({ transport: async (_path, options) => options.body });
  const rows = [{ media_asset_id: 'photo', display_order: 2, captions: { en: 'Visit' }, is_cover: true }];
  assert.deepEqual(await api.setAlbumPlacements('draft', rows, 'read'), {
    placements: rows, expected_version: 'read',
  });
});
