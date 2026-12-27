import { Buffer } from 'node:buffer';
import { randomUUID } from 'node:crypto';
import { expect,test } from '@playwright/test';
import process from 'node:process';
import { signedIn } from './content-session';

test('edit, independently publish and reload released wording across origins', async ({browser})=>{
  test.skip(!process.env.LDC_A7_LIVE_API, 'Requires disposable API');
  const editor=await signedIn(browser,604,'/bureau/contenu-media');
  await editor.page.getByRole('combobox',{name:'Kind',exact:true}).selectOption('news');
  await editor.page.getByLabel('Slug',{exact:true}).fill('browser-news');
  await editor.page.getByRole('button',{name:'Save item',exact:true}).click();
  await editor.page.getByLabel('Title',{exact:true}).fill('Synthetic campus news');
  await editor.page.getByLabel('Body',{exact:true}).fill('Durable edition from the local API');
  await editor.page.getByRole('button',{name:'Save revision',exact:true}).click();
  await editor.page.getByRole('button',{name:'Create draft release',exact:true}).click();
  await expect(editor.page.getByRole('combobox',{name:'Release',exact:true}).locator('option').last()).toContainText('draft');
  await editor.page.reload();
  await editor.page.getByRole('combobox',{name:'Existing item',exact:true}).selectOption({label:'browser-news'});
  await expect(editor.page.getByRole('combobox',{name:'Kind',exact:true})).toHaveValue('news');
  await expect(editor.page.getByRole('combobox',{name:'Revision',exact:true}).locator('option')).toContainText('Synthetic campus news');
  const publisher=await signedIn(browser,601,'/bureau/contenu-media');
  await publisher.page.getByRole('combobox',{name:'Existing item',exact:true}).selectOption({label:'browser-news'});
  await publisher.page.getByRole('combobox',{name:'Release',exact:true}).selectOption({index:1});
  await publisher.page.getByRole('button',{name:'Publish',exact:true}).click();
  await expect(publisher.page.getByRole('combobox',{name:'Release',exact:true}).locator('option').last()).toContainText('published');
  const guest=await browser.newPage();
  await guest.goto('/#/actualites');
  await guest.getByRole('link',{name:'Synthetic campus news'}).click();
  await guest.setViewportSize({width:390,height:844});
  await guest.reload();
  await expect(guest.getByText('Durable edition from the local API')).toBeVisible();
  expect(await guest.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
  await editor.context.close();await publisher.context.close();await guest.close();
});

test('member uploads, assigns, retrieves and removes a cleared profile image across reloads', async ({browser}) => {
  test.skip(!process.env.LDC_A7_LIVE_API, 'Requires disposable API');
  test.setTimeout(100000);
  const member = await signedIn(browser,1,'/membre/profil');
  const staff = await signedIn(browser,601,'/bureau/contenu-media');
  const pageErrors = [];
  staff.page.on('pageerror', e => pageErrors.push(e.message));
  try {
    const sample = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC','base64');
    const panel=member.page.getByRole('region',{name:'Profile photo'});
    let previousAssignment = null;
    for (const name of ['initial.png', 'replacement.png']) {
      const registered=member.page.waitForResponse(r=>r.url().endsWith('/media-assets') && r.request().method()==='POST');
      await panel.locator('input[type=file]').setInputFiles({name,mimeType:'image/png',buffer:sample});
      const uploaded = await registered;
      expect(uploaded.status()).toBe(200);
      const {media_asset_id:asset}=await uploaded.json();
      await staff.page.reload();
      await staff.page.getByRole('button',{name:'Media and consent'}).click();
      await expect(staff.page.getByRole('heading',{name:'Media library'}),pageErrors.join(' ')).toBeVisible();
      await staff.page.getByRole('combobox',{name:'Asset',exact:true}).selectOption(asset);
      await staff.page.getByRole('button',{name:'Run fixture scanner'}).click();
      await expect(staff.page.getByLabel('Asset',{exact:true}).locator('option:checked')).toContainText('clean');
      await staff.page.getByLabel('Approval reference').fill('Reviewed local sample');
      await staff.page.getByRole('button',{name:'Clear asset'}).click();
      await expect(staff.page.getByLabel('Asset',{exact:true}).locator('option:checked')).toContainText('cleared');
      await member.page.reload();
      await panel.getByLabel('Your images').selectOption(asset);
      const assigned = member.page.waitForResponse(response => response.url().endsWith('/me/profile-image') && response.request().method()==='PUT');
      await panel.getByRole('button',{name:'Assign photo'}).click();
      const assignment = await assigned;
      expect(assignment.status()).toBe(200);
      const row = await assignment.json();
      expect(row.media_asset_id).toBe(asset);
      expect(row.replacement_of_id).toBe(previousAssignment);
      previousAssignment = row.profile_image_assignment_id;
      await expect(panel.getByRole('img')).toBeVisible();
      await member.page.reload();
      await expect.poll(()=>panel.getByRole('img').evaluate(img=>img.naturalWidth)).toBe(1);
    }
    await panel.getByRole('button',{name:'Remove photo'}).click();
    await expect(panel.getByText('No photo assigned')).toBeVisible();
    await member.page.reload();
    await expect(panel.getByText('No photo assigned')).toBeVisible();
  } finally {
    await member.context.close();
    await staff.context.close();
  }
});

test('partner publication preserves languages and displays the released fallback direction', async ({browser}) => {
  test.skip(!process.env.LDC_A7_LIVE_API, 'Requires disposable API');
  test.setTimeout(80000);
  const editor = await signedIn(browser, 604, '/bureau/contenu-media');
  const publisher = await signedIn(browser, 601, '/bureau/contenu-media');
  const guest = await browser.newPage();
  const page = editor.page;
  const button = name => page.getByRole('button', {name, exact:true});
  async function saveWording(lang, title) {
    await page.getByRole('combobox', {name:'Language',exact:true}).selectOption(lang);
    await page.getByLabel('Title', {exact:true}).fill(title);
    await button('Save revision').click();
    await expect(page.getByRole('combobox', {name:lang.toUpperCase(),exact:true}).locator('option:checked')).toContainText(title);
  }
  async function publish() {
    const created = page.waitForResponse(r=>r.url().endsWith('/releases') && r.request().method()==='POST');
    await button('Create draft release').click();
    const draft = await created;
    expect(draft.status()).toBe(200);
    const {content_release_id} = await draft.json();
    await publisher.page.reload();
    await publisher.page.getByRole('combobox', {name:'Existing item',exact:true}).selectOption({label:'browser-partner'});
    await publisher.page.getByRole('combobox', {name:'Release',exact:true}).selectOption(content_release_id);
    await publisher.page.getByRole('button', {name:'Publish', exact:true}).click();
    await expect(publisher.page.getByRole('combobox', {name:'Release',exact:true}).locator('option:checked')).toContainText('published');
  }
  async function checkProfile(locale, title, actual) {
    await guest.evaluate(language => localStorage.setItem('ldc-public-language', language), locale);
    await guest.reload();
    const profile = guest.locator('article').filter({has:guest.getByRole('heading', {name:title, exact:true})});
    await expect(profile).toBeVisible();
    await expect(profile).toHaveAttribute('lang', actual);
    await expect(profile).toHaveAttribute('dir', actual === 'ar' ? 'rtl' : 'ltr');
  }
  try {
    await button('Partners').click();
    await page.getByLabel('Name', {exact:true}).fill('Private fixture designation');
    await button('Save partner').click();
    await expect(page.getByRole('combobox', {name:'Partner',exact:true}).locator('option:checked')).toHaveText('Private fixture designation');
    await button('Content').click();
    await page.getByLabel('Slug', {exact:true}).fill('browser-partner');
    await page.getByRole('combobox', {name:'Kind',exact:true}).selectOption('partner_presentation');
    await page.getByRole('combobox', {name:'Partner',exact:true}).selectOption({label:'Private fixture designation'});
    await button('Save item').click();
    await saveWording('ar','شريك النادي');
    await publish();
    await guest.goto('/#/a-propos');
    await checkProfile('fr','شريك النادي','ar');
    await saveWording('en','Club partner');
    await saveWording('fr','Partenaire du club');
    await publish();
    for (const [lang,title] of [['fr','Partenaire du club'],['en','Club partner'],['ar','شريك النادي']]) {
      await checkProfile(lang,title,lang);
      await expect(guest.getByText('Private fixture designation')).toHaveCount(0);
    }
  } finally {
    await Promise.all([editor.context.close(), publisher.context.close(), guest.close()]);
  }
});

test('a saved cover and explicit grant open the restricted album after reload', async ({browser, request}) => {
  test.skip(!process.env.LDC_A7_LIVE_API, 'Requires disposable API');
  test.setTimeout(60000);
  const sessions = JSON.parse(process.env.LDC_A7_SESSIONS);
  async function post(path, subject, data) {
    const response = await request.post(process.env.LDC_A7_LIVE_API + '/api/v1/' + path, {
      data, headers:{Authorization:'Bearer ' + sessions[subject], 'Idempotency-Key':randomUUID()},
    });
    expect(response.status()).toBe(200);
    return response.json();
  }
  const {media_asset_id:asset} = await post('media-assets',604,{
    purpose:'gallery_private',media_kind:'image',classification:'restricted',declared_mime:'image/png',
    content_base64:'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC',
  });
  await post(`media-assets/${asset}/scans`,601,{scan_status:'unavailable'});
  await post(`media-assets/${asset}/releases`,601,{approval_ref:'Reviewed fixture'});
  const {content_item_id:item} = await post('content/items',604,{slug:'browser-album',content_kind:'album'});
  const {content_revision_id:revision} = await post(`content/${item}/revisions`,604,{language:'en',title:'Field visit'});
  const {content_release_id:release} = await post(`content/${item}/releases`,604,{visibility:'restricted',revision_ids:[revision]});
  await post(`albums/${release}/access-grants`,604,{
    person_id:'00000000-0000-4000-8000-000000060400',authority_evidence:'Synthetic editor',
  });
  const editor = await signedIn(browser,604,'/bureau/contenu-media');
  const member = await signedIn(browser,1,'/galerie');
  try {
    const page = editor.page;
    await page.getByRole('button',{name:'Media and consent'}).click();
    await page.getByRole('combobox',{name:'Asset',exact:true}).selectOption(asset);
    await page.getByRole('combobox',{name:'Album release',exact:true}).selectOption(release);
    await page.getByLabel('Caption (en)',{exact:true}).fill('Campus visit');
    await page.getByLabel('Cover',{exact:true}).check();
    await page.getByRole('button',{name:'Append selected photo'}).click();
    const placements = page.waitForResponse(r=>r.url().endsWith('/placements') && r.request().method()==='PUT');
    await page.getByRole('button',{name:'Save placement order'}).click();
    expect((await placements).status()).toBe(200);
    await post(`content/releases/${release}/publish`,601);
    await member.page.reload();
    await expect(member.page.getByText('No publications yet.')).toBeVisible();
    await page.getByLabel('Grantee person ID').fill('00000000-0000-4000-8000-000000000101');
    await page.getByLabel('Authority evidence').fill('Local album access decision');
    const grant = page.waitForResponse(r=>r.url().endsWith('/access-grants') && r.request().method()==='POST');
    await page.getByRole('button',{name:'Grant access'}).click();
    expect((await grant).status()).toBe(200);
    await member.page.reload();
    const albumLink = member.page.getByRole('link',{name:'Field visit'});
    await expect.poll(()=>albumLink.locator('img').evaluate(img=>img.naturalWidth)).toBe(1);
    await albumLink.click();
    await member.page.reload();
    await member.page.getByRole('button',{name:'Campus visit'}).click();
    const viewer = member.page.getByRole('dialog',{name:'Campus visit'});
    await expect.poll(()=>viewer.getByRole('img').evaluate(img=>img.naturalWidth)).toBe(1);
    await member.page.keyboard.press('Escape');
    await expect(viewer).toHaveCount(0);
  } finally {
    await Promise.all([member.context.close(), editor.context.close()]);
  }
});

test('takedown decisions identify the exact parent and conceal an ungranted album', async ({browser,request}) => {
  test.skip(!process.env.LDC_A7_LIVE_API, 'Requires disposable API');
  test.setTimeout(80000);
  const sessions = JSON.parse(process.env.LDC_A7_SESSIONS);
  async function command(path, data, method='POST', subject=601) {
    const response = await request.fetch(process.env.LDC_A7_LIVE_API + '/api/v1/' + path, {
      method, data, headers:{Authorization:'Bearer ' + sessions[subject], 'Idempotency-Key':randomUUID()},
    });
    expect(response.status()).toBe(200);
    return response.json();
  }
  const {media_asset_id:asset} = await command('media-assets',{
    purpose:'gallery_private',media_kind:'image',classification:'public',declared_mime:'image/png',
    content_base64:'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC',
  });
  await command(`media-assets/${asset}/scans`,{});
  await command(`media-assets/${asset}/releases`,{approval_ref:'Synthetic sample'});
  const {media_subject_id} = await command('media-subjects',{protected_designation:'Synthetic subject'});
  await command(`media-assets/${asset}/depictions`,{media_subject_id,identification_basis:'Synthetic evidence'});
  const {consent_grant_id} = await command('media-consents',{
    media_subject_id,authorized_purpose:'gallery_private',asset_ids:[asset],evidence_description:'Synthetic evidence',
  });
  const releases = [];
  for (const slug of ['review-visit','review-trip','review-protected']) {
    const {content_item_id:item} = await command('content/items',{slug,content_kind:'album'});
    const {content_revision_id:rev} = await command(`content/${item}/revisions`,{language:'en',title:slug});
    const {content_release_id:rel} = await command(`content/${item}/releases`,{
      revision_ids:[rev],visibility:slug==='review-visit'?'public':'restricted',
    });
    await command(`albums/${rel}/placements`,{placements:[{display_order:1,media_asset_id:asset,is_cover:true}]},'PUT');
    if (slug==='review-trip') await command(`albums/${rel}/access-grants`,{
      person_id:'00000000-0000-4000-8000-000000060100',authority_evidence:'Synthetic reviewer grant',
    });
    await command(`content/releases/${rel}/publish`);
    releases.push(rel);
  }
  await command(`media-consents/${consent_grant_id}/withdrawals`,{evidence_description:'Synthetic withdrawal'});
  const {page,context}=await signedIn(browser,601,'/bureau/contenu-media');
  try {
    await page.getByRole('button',{name:'Media and consent'}).click();
    await page.getByRole('button',{name:'Load pending reviews'}).click();
    const first = page.getByRole('form',{name:/review-visit/});
    const second = page.getByRole('form',{name:/review-trip/});
    const hidden = page.getByRole('form',{name:/Protected parent/});
    await expect(first).toContainText(releases[0]);
    await expect(second).toContainText(releases[1]);
    await expect(first).toContainText(asset);
    await expect(second).toContainText(asset);
    await expect(hidden).toHaveCount(1);
    for (const value of [releases[2],'review-protected',asset]) await expect(hidden).not.toContainText(value);
    await second.getByLabel('Residual exposure').fill('Prior synthetic copies');
    await second.getByRole('checkbox',{name:/Confirm this target.*review-trip/}).check();
    await second.getByRole('button',{name:'Apply decision'}).click();
    await expect(second).toHaveCount(0);
    await expect(first).toBeVisible();
    const removed = await command('publication-reviews?disposition=removed',undefined,'GET');
    expect(removed.map(row=>row.content_release_id)).toEqual([releases[1]]);
  } finally { await context.close(); }
});

function client(request){
  const base=process.env.LDC_A7_LIVE_API;
  test.skip(!base, 'Requires disposable API');
  if(new URL(base).hostname!=='127.0.0.1') throw Error('fixture only');
  const sessions=JSON.parse(process.env.LDC_A7_SESSIONS);
  return async (path,data,method='POST',subject=601)=>{
    const res=await request.fetch(base+'/api/v1/'+path,{data,method,headers:{Authorization:'Bearer '+sessions[subject],'Idempotency-Key':randomUUID()}});
    expect(res.status(),path).toBe(200);
    return res.json();
  };
}
async function photo(api, classification = 'public'){
  const {media_asset_id:a}=await api('media-assets',{purpose:'gallery_private',media_kind:'image',classification,declared_mime:'image/png',content_base64:'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC'});
  await api('media-assets/'+a+'/scans',{});
  await api('media-assets/'+a+'/releases',{approval_ref:'Synthetic approved sample'});
  return a;
}
async function version(api,slug,visibility='public',item=null,kind='album'){
  if(!item) item=(await api('content/items',{slug,content_kind:kind})).content_item_id;
  const {content_revision_id:rev}=await api('content/'+item+'/revisions',{title:slug,language:'en'});
  const {content_release_id:r}=await api('content/'+item+'/releases',{revision_ids:[rev],visibility});
  return [item,r];
}
const button=(page,name)=>page.getByRole('button',{name,exact:true});
const box=(page,name)=>page.getByRole('combobox',{name,exact:true});
const response=(page,suffix)=>page.waitForResponse(r=>r.url().endsWith(suffix)&&['PUT','POST'].includes(r.request().method()));

test('current-only album grant restores both selectors and revocation removes them', async ({browser, request}) => {
  const api = client(request);
  const [item, old] = await version(api, 'prior-visit', 'restricted');
  const admin = {person_id:'00000000-0000-4000-8000-000000060100', authority_evidence:'Synthetic administrator'};
  await api(`albums/${old}/access-grants`, admin);
  await api(`content/releases/${old}/publish`);
  const [, current] = await version(api, 'Current visit', 'restricted', item);
  await api(`albums/${current}/access-grants`, admin);
  const {album_access_grant_id: grant} = await api(`albums/${current}/access-grants`, {
    person_id:'00000000-0000-4000-8000-000000060600', authority_evidence:'Current editor',
  });
  const a = await photo(api, 'restricted');
  await api(`albums/${current}/placements`, {
    placements: [{media_asset_id:a, display_order:1, captions:{en:'Current caption'}}],
  }, 'PUT');
  await api(`content/releases/${current}/publish`);
  const {page, context} = await signedIn(browser, 606, '/bureau/contenu-media');
  const items = box(page, 'Existing item');
  const albums = box(page, 'Album release').first();
  try {
    for (let pass = 0; pass < 2; pass++) {
      if (pass) await page.reload();
      await items.selectOption(item);
      await expect(box(page, 'Revision').locator('option')).toHaveCount(1);
      await expect(box(page, 'Revision')).toContainText('Current visit');
      await expect(box(page, 'Release').locator(`option[value="${old}"]`)).toHaveCount(0);
      await button(page, 'Media and consent').click();
      await albums.selectOption(current);
      await expect(albums.locator(`option[value="${old}"]`)).toHaveCount(0);
      await expect(page.getByLabel('Caption (en)', {exact:true})).toHaveValue('Current caption');
    }
    await button(page, 'Remove photo').click();
    await api(`albums/access-grants/${grant}/revocations`);
    const denied = response(page, `/albums/${current}/placements`);
    await button(page, 'Save placement order').click();
    expect((await denied).status()).toBe(403);
    await expect(albums.locator(`option[value="${current}"]`)).toHaveCount(0);
    await page.reload();
    await expect(items).toBeVisible();
    await expect(items.locator(`option[value="${item}"]`)).toHaveCount(0);
    await button(page, 'Media and consent').click();
    await expect(albums).toBeVisible();
    await expect(albums.locator(`option[value="${current}"]`)).toHaveCount(0);
    expect((await api(`albums/${current}`, undefined, 'GET')).items[0].media_asset_id).toBe(a);
  } finally { await context.close(); }
});

test('stale removal conflicts and preserves the other visible cover across reload', async ({browser, request}) => {
  const api = client(request);
  const [, rel] = await version(api, 'two-visible');
  const a = await photo(api), b = await photo(api);
  const url = `albums/${rel}/placements`;
  await api(url, {placements:[
    {media_asset_id:a,display_order:1,is_cover:true,captions:{en:'Cover'}},
    {media_asset_id:b,display_order:2},
  ]}, 'PUT');
  await api(`content/releases/${rel}/publish`);
  const {page, context} = await signedIn(browser, 601, '/bureau/contenu-media');
  async function openAlbum() {
    await button(page, 'Media and consent').click();
    await box(page,'Album release').first().selectOption(rel);
  }
  try {
    await openAlbum();
    const remove = button(page, 'Remove photo');
    await expect(remove).toHaveCount(2);
    await remove.first().click();
    const ws = await api('content-workspace', undefined, 'GET');
    const version = ws.releases.find(r => r.id === rel).placement_version;
    const second = ws.placements.find(p => p.release === rel && p.media_asset_id === b);
    await api(url, {expected_version:version, remove_placement_ids:[second.album_placement_id]}, 'PUT');
    const stale = response(page, url);
    await button(page,'Save placement order').click();
    expect((await stale).status()).toBe(409);
    await page.reload();
    await openAlbum();
    await expect(remove).toHaveCount(1);
    await expect(remove.locator('..')).toContainText(a);
    await expect(page.getByLabel('Cover', {exact:true})).toBeChecked();
    await remove.click();
    const last = response(page, url);
    await button(page,'Save placement order').click();
    expect((await last).status()).toBe(200);
    await page.reload();
    await openAlbum();
    await expect(remove).toHaveCount(0);
    expect((await api(`albums/${rel}`,undefined,'GET')).items).toEqual([]);
  } finally { await context.close(); }
});

test('removing one visible photo preserves another pending review',async({browser,request})=>{
  const api=client(request);
  const a=await photo(api), b=await photo(api), c=await photo(api);
  const {media_subject_id}=await api('media-subjects',{protected_designation:'Synthetic subject'});
  await api('media-assets/'+a+'/depictions',{media_subject_id,identification_basis:'Synthetic evidence'});
  const {consent_grant_id:g}=await api('media-consents',{media_subject_id,authorized_purpose:'gallery_private',asset_ids:[a],evidence_description:'Synthetic permission'});
  const targets=[];
  for(const slug of ['sibling-control','sibling-removal']){
    const [,r]=await version(api,slug);
    await api('albums/'+r+'/placements',{placements:[{media_asset_id:a,display_order:1,is_cover:true},{media_asset_id:b,display_order:2}]},'PUT');
    await api('content/releases/'+r+'/publish');
    targets.push(r);
  }
  await api('media-consents/'+g+'/withdrawals',{evidence_description:'Synthetic withdrawal'});
  const {page,context}=await signedIn(browser,601,'/bureau/contenu-media');
  try {
    await button(page,'Media and consent').click();
    await box(page,'Album release').first().selectOption(targets[1]);
    const remove=button(page,'Remove photo');
    await expect(remove).toHaveCount(1);
    await expect(remove.locator('..')).toContainText(b);
    await remove.click();
    const saved=response(page,'/albums/'+targets[1]+'/placements');
    await button(page,'Save placement order').click();
    const save=await saved;
    expect(save.status()).toBe(200);
    const ws = await api('content-workspace',undefined,'GET');
    const requestBody = save.request().postDataJSON();
    expect(Object.keys(requestBody).sort()).toEqual(['expected_version','remove_placement_ids']);
    expect(requestBody.remove_placement_ids).toHaveLength(1);
    expect(ws.placements.filter(p=>p.release===targets[1])).toEqual([]);
    expect(ws.placements.filter(p=>p.release===targets[0]).map(p=>p.media_asset_id)).toEqual([b]);
    expect((await api('albums/'+targets[1],undefined,'GET')).items).toEqual([]);
    await button(page,'Load pending reviews').click();
    const status=[];
    for(const slug of ['sibling-control','sibling-removal']){
      const form=page.getByRole('form',{name:new RegExp(slug)});
      await expect(form).toContainText(a);
      await form.getByRole('combobox',{name:'Decision',exact:true}).selectOption('replaced');
      await form.getByLabel('Replacement asset').fill(c);
      await form.getByLabel('Residual exposure').fill('Synthetic copy');
      await form.getByRole('checkbox').check();
      const result=response(page,'/resolutions');
      await button(form,'Apply decision').click();
      const res=await result;
      status.push(res.status());
      if(res.status()===200) await expect(form).toHaveCount(0);
    }
    await page.reload();
    await button(page,'Media and consent').click();
    await button(page,'Load pending reviews').click();
    const pending=await api('publication-reviews?disposition=pending',undefined,'GET');
    const after=await api('albums/'+targets[1],undefined,'GET');
    expect(pending.some(p=>targets.includes(p.content_release_id))).toBe(false);
    const control=await api('albums/'+targets[0],undefined,'GET');
    expect(control.items.map(p=>p.media_asset_id)).toEqual([c,b]);
    await box(page,'Album release').first().selectOption(targets[1]);
    await expect(remove).toHaveCount(1);
    await expect(remove.locator('..')).toContainText(c);
    expect(status).toEqual([200,200]);
    expect(after.items.map(p=>p.media_asset_id)).toEqual([c]);
  }finally{await context.close()}
});
