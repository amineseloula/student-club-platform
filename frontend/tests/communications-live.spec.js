import { expect, test } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import process from 'node:process';

const live = Boolean(process.env.LDC_A7_LIVE_API);
const fixtureId = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

async function signedIn(browser, subject, hash) {
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const token = JSON.parse(process.env.LDC_A7_SESSIONS)[subject];
  const user = { id: fixtureId(subject), email: `fixture${subject}@estin.dz`, email_confirmed_at: '2020-01-01T00:00:00Z' };
  await context.addInitScript(({ token, user }) => {
    if (location.hostname !== '127.0.0.1' || localStorage.getItem('ldc-browser-fixture-started')) return;
    localStorage.setItem('ldc-browser-fixture-started', '1');
    localStorage.setItem('ldc-auth-session', JSON.stringify({
      access_token: token, refresh_token: 'browser-fixture-refresh', token_type: 'bearer',
      expires_at: Math.floor(Date.now() / 1000) + 260, expires_in: 260, user,
    }));
  }, { token, user });
  // Auth is the only intercepted provider. Every business request reaches FastAPI.
  await context.route('https://auth.fixture.invalid/auth/v1/**', async (route) => {
    const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    await (route.request().method() === 'OPTIONS'
      ? route.fulfill({ status: 204, headers })
      : route.fulfill({ json: user, headers }));
  });
  const page = await context.newPage();
  await page.goto(`/#${hash}`);
  return { context, page };
}

test.describe('Package C against the local FastAPI API and PostgreSQL', () => {
  test.skip(!live, 'Run with the disposable communications browser harness');

  test('mobile contact and desktop staff correspondence persist one exchange', async ({ browser }) => {
    const guest = await browser.newContext({ viewport: { width: 390, height: 844 } });
    const page = await guest.newPage();
    await page.goto('/#/contact');
    await expect(page.getByRole('heading', { name: 'Contact the club' })).toBeVisible();
    await page.getByLabel('Full name').fill('Browser Fixture Visitor');
    await page.getByLabel('Reply email address').fill('browser@example.invalid');
    await page.getByLabel('Subject', { exact: true }).fill('Browser inquiry');
    await page.getByLabel('Message', { exact: true }).fill('A question written on a phone');
    await page.getByRole('checkbox', { name: /I agree/ }).check();
    await page.getByRole('button', { name: 'Send', exact: true }).click();
    await expect(page.getByRole('heading', { name: 'Message received' })).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390);

    const staff = await signedIn(browser, 504, '/bureau/messages');
    await staff.page.getByRole('link', { name: 'Browser inquiry' }).click();
    await expect(staff.page.getByText('A question written on a phone')).toBeVisible();
    await staff.page.getByRole('button', { name: 'Mark read', exact: true }).click();
    await expect(staff.page.getByRole('button', { name: 'Mark read', exact: true })).toHaveCount(0);
    await staff.page.getByLabel('Reply', { exact: true }).fill('A durable synthetic reply');
    await staff.page.getByRole('button', { name: 'Send', exact: true }).click();
    await expect(staff.page.getByText('A durable synthetic reply')).toBeVisible();
    await expect(async () => {
      await staff.page.getByRole('button', { name: 'Refresh conversation', exact: true }).click();
      await expect(staff.page.getByText('Delivered', { exact: true })).toBeVisible({ timeout: 1000 });
    }).toPass({ timeout: 15_000 });
    await staff.page.reload();
    await expect(staff.page.getByText('A durable synthetic reply')).toBeVisible();
    await expect(staff.page.getByText('1. Completed')).toBeVisible();
    await guest.close();
    await staff.context.close();
  });

  test('staff resolves synthetic inbound evidence and can review the persisted decision', async ({ browser, request }) => {
    const conversation = fixtureId(93001);
    const replyRef = 'synthetic-unmatched-reply';
    const sender = 'reviewer-fixture@example.invalid';
    const token = JSON.parse(process.env.LDC_A7_SESSIONS)[504];
    const queued = await request.post(process.env.LDC_A7_LIVE_API + '/api/v1/staff/contact-conversations/inbound-evidence', {
      headers: { Authorization: 'Bearer ' + token },
      data: {
        provider_namespace: 'synthetic.capture.invalid', external_message_ref: 'review-browser-message',
        in_reply_to_ref: replyRef, external_correspondent: sender, message: 'Fixture inbound evidence',
      },
    });
    expect(queued.ok()).toBeTruthy();
    expect((await queued.json()).outcome).toBe('pending_manual_review');
    const { page, context } = await signedIn(browser, 504, '/bureau/messages/revision');
    const evidence = page.getByRole('listitem').filter({ hasText: 'review-browser-message' });
    await expect(evidence.getByText(sender)).toBeVisible();
    await expect(evidence.getByText(replyRef)).toBeVisible();
    await expect(evidence.getByText('synthetic.capture.invalid')).toBeVisible();
    await evidence.getByLabel('Conversation reference').fill(conversation);
    await evidence.getByLabel('Resolution note').fill('Matched by the fixture reviewer');
    await evidence.getByRole('button', { name: 'Attach to conversation' }).click();
    await expect(evidence).toHaveCount(0);
    await page.goto('/#/bureau/messages/' + conversation);
    await page.reload();
    const record = page.getByRole('listitem').filter({ hasText: 'Fixture inbound evidence' });
    await expect(record.getByText(sender)).toBeVisible();
    await expect(record.getByText(/Matched by the fixture reviewer/)).toContainText(/Reviewed by [a-f0-9-]{36}/);
    await expect(record.getByText('Received after review')).toBeVisible();
    await context.close();
  });

  test('publishes multiple translations and audiences with mobile RTL and saved notification state', async ({ browser }) => {
    const member = await signedIn(browser, 1, '/membre/notifications/preferences');
    const setting = member.page.getByRole('checkbox', { name: 'Announcements · In-app' });
    await setting.click();
    await expect(setting).toBeChecked();

    const staff = await signedIn(browser, 501, '/bureau/annonces/nouvelle');
    await staff.page.getByLabel('Editorial title').fill('Browser editor edition');
    await staff.page.getByRole('group', { name: 'English', exact: true }).getByLabel('Subject').fill('Browser announcement');
    await staff.page.getByRole('group', { name: 'English', exact: true }).getByLabel('Message').fill('A public English edition');
    await staff.page.getByRole('button', { name: 'Add Français' }).click();
    await staff.page.getByRole('group', { name: 'Français', exact: true }).getByLabel('Subject').fill('Annonce navigateur');
    await staff.page.getByRole('group', { name: 'Français', exact: true }).getByLabel('Message').fill('Une édition publique');
    await staff.page.getByRole('button', { name: 'Add العربية' }).click();
    await staff.page.getByRole('group', { name: 'العربية', exact: true }).getByLabel('Subject').fill('إعلان تجريبي');
    await staff.page.getByRole('group', { name: 'العربية', exact: true }).getByLabel('Message').fill('رسالة النادي العامة');
    await staff.page.getByRole('group', { name: 'Audience criteria', exact: true }).getByRole('button', { name: 'Add' }).click();
    await staff.page.getByRole('group', { name: 'Audience criteria 2' }).getByRole('combobox').selectOption('role');
    await staff.page.getByLabel('Role names, separated by commas').fill('editor,treasurer');
    await staff.page.getByLabel('Attachment UUIDs, separated by commas').fill(fixtureId(50401));
    await staff.page.getByRole('button', { name: 'Save', exact: true }).click();
    const focused = staff.page.getByRole('listitem').filter({ has: staff.page.getByRole('heading', { name: 'Browser editor edition' }) });
    await expect(focused).toBeFocused();
    await focused.getByRole('link', { name: 'Edit', exact: true }).click();
    await staff.page.getByRole('group', { name: 'English', exact: true }).locator('textarea').fill('Updated English edition');
    await staff.page.getByRole('button', { name: 'Save', exact: true }).click();
    await expect(staff.page).toHaveURL(/\/bureau\/annonces\/edition\//);
    const savedId = new URL(staff.page.url()).hash.split('/').at(-1);
    const edition = focused.filter({ has: staff.page.locator('a[href$="/' + savedId + '/modifier"]') });
    await expect(edition).toBeFocused();
    await expect(focused.filter({ hasText: 'Archived' })).toHaveCount(1);
    await staff.page.reload();
    await edition.getByRole('button', { name: 'Publish now' }).click();
    await expect(edition.getByText(/Published/)).toBeVisible();

    const mobile = await browser.newContext({ viewport: { width: 390, height: 844 } });
    const publicPage = await mobile.newPage();
    await publicPage.goto('/#/annonces');
    await publicPage.getByRole('link', { name: 'Browser announcement' }).click();
    await expect(publicPage.getByText('Updated English edition')).toBeVisible();
    const attachment = publicPage.waitForEvent('download');
    await publicPage.getByRole('button', { name: 'Download attachment 1' }).click();
    const download = await attachment;
    expect(download.suggestedFilename()).toBe(`announcement-${fixtureId(50401)}.png`);
    const bytes = Array.from(await readFile(await download.path()));
    expect(await publicPage.evaluate(async (data) => {
      const picture = await createImageBitmap(new Blob([new Uint8Array(data)], { type: 'image/png' }));
      return [picture.width, picture.height];
    }, bytes)).toEqual([1, 1]);
    await publicPage.getByRole('button', { name: 'FR', exact: true }).click();
    await expect(publicPage.getByRole('heading', { name: 'Annonce navigateur' })).toBeVisible();
    await publicPage.getByRole('button', { name: 'AR', exact: true }).click();
    await expect(publicPage.locator('html')).toHaveAttribute('dir', 'rtl');
    await expect(publicPage.getByRole('heading', { name: 'إعلان تجريبي' })).toBeVisible();
    expect(await publicPage.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390);

    await member.page.goto('/#/membre/notifications');
    await expect(async () => {
      await member.page.reload();
      await expect(member.page.getByText('A new club announcement is available.')).toBeVisible({ timeout: 1500 });
    }).toPass({ timeout: 20_000 });
    await expect(member.page.getByRole('link', { name: /Notifications \([1-9]/ })).toBeVisible();
    const notice = member.page.getByRole('listitem').filter({ hasText: 'A new club announcement is available.' });
    await notice.getByRole('button', { name: 'Mark read', exact: true }).click();
    await member.page.reload();
    await expect(notice.getByRole('button', { name: 'Mark unread', exact: true })).toBeVisible();
    await staff.context.close();
    await member.context.close();
    await mobile.close();
  });
});
