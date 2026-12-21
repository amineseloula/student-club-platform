import { expect, test } from '@playwright/test';
import process from 'node:process';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { clubDateTime } from '../src/pages/Identity/clubCalendar.js';

const live = Boolean(process.env.LDC_A7_LIVE_API);
const reference = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

async function signedIn(browser, subject, route, viewport, timezoneId) {
  const context = await browser.newContext({ viewport, timezoneId });
  const token = JSON.parse(process.env.LDC_A7_SESSIONS)[subject];
  const user = { id: reference(subject), email: `fixture${subject}@estin.dz`, email_confirmed_at: '2020-01-01T00:00:00Z' };
  await context.addInitScript(({ token, user }) => {
    if (location.hostname !== '127.0.0.1' || localStorage.getItem('ldc-browser-fixture-started')) return;
    localStorage.setItem('ldc-browser-fixture-started', '1');
    localStorage.setItem('ldc-public-language', 'fr');
    localStorage.setItem('ldc-auth-session', JSON.stringify({
      access_token: token, refresh_token: 'browser-fixture-refresh', token_type: 'bearer',
      expires_at: Math.floor(Date.now() / 1000) + 260, expires_in: 260, user,
    }));
  }, { token, user });
  // Only provider operations are simulated. /api/v1 requests go to the disposable FastAPI process.
  await context.route('https://auth.fixture.invalid/auth/v1/**', async (request) => {
    const headers = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,POST,OPTIONS', 'access-control-allow-headers': '*' };
    if (request.request().method() === 'OPTIONS' || request.request().url().endsWith('/logout')) {
      await request.fulfill({ status: 204, headers });
    } else {
      await request.fulfill({ json: user, headers });
    }
  });
  const page = await context.newPage();
  await page.goto(`/#${route}`);
  return { page, context };
}

async function confirm(page, title) {
  await page.getByRole('dialog', { name: title }).getByRole('button', { name: 'Confirmer l’action' }).click();
}

async function applyMembership(page, year, button) {
  await page.getByLabel('Année universitaire', { exact: true }).selectOption(reference(year));
  await page.getByLabel('Filière').selectOption(reference(902));
  await page.getByLabel('Niveau d’études').selectOption(reference(903));
  await page.getByLabel('J’accepte ces conditions d’adhésion').check();
  const submitted = page.waitForResponse((response) => response.url().endsWith('/api/v1/membership-requests') && response.request().method() === 'POST');
  await page.getByRole('button', { name: button }).click();
  await expect(page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
  const application = await (await submitted).json();
  expect(application).toMatchObject({ year_id: reference(year), status: 'pending' });
  return application.id;
}

async function approveApplication(page, id) {
  await page.goto('/#/bureau/candidatures');
  await page.reload();
  await page.getByRole('button', { name: 'Ouvrir le dossier' }).first().click();
  await page.locator('#membership-outcome').selectOption('approved');
  await page.locator('#membership-basis').fill('Examen local du dossier');
  await page.getByRole('button', { name: 'Confirmer l’action' }).click();
  const decision = page.waitForResponse((response) => /\/membership-requests\/[^/]+\/decisions$/.test(response.url()));
  await confirm(page, 'Approuver');
  expect(await (await decision).json()).toMatchObject({ id, status: 'approved' });
  await expect(page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
}

test.describe('Package A against FastAPI and PostgreSQL 17.12', () => {
  test.skip(!live, 'Run with the disposable native PostgreSQL browser harness');
  test.describe.configure({ mode: 'default' });

  test('mobile admission and renewal use real membership decisions and Finance coverage', async ({ browser }, info) => {
    test.setTimeout(45_000);
    const mobile = await signedIn(browser, 318, '/membre/adhesion', { width: 390, height: 844 });
    const staff = await signedIn(browser, 4, '/membre/adhesion', { width: 1280, height: 900 });
    await expect(staff.page.getByRole('definition').filter({ hasText: /^Active$/ })).toBeVisible();
    await expect(staff.page.getByText('Couverture indisponible', { exact: true })).toBeVisible();
    const covered = await signedIn(browser, 1, '/membre/adhesion');
    await expect(covered.page.getByText('Couverte', { exact: true })).toBeVisible();
    await covered.page.goto('/#/membre/parametres');
    await covered.page.getByRole('main').getByRole('button', { name: 'Se déconnecter', exact: true }).click();
    await expect(covered.page.getByRole('heading', { name: /accès.*restreint/i })).toBeVisible();
    await covered.context.close();
    await staff.page.goto('/#/a-propos');
    await expect(staff.page.getByText('Approved Fixture President', { exact: true })).toBeVisible();
    await staff.page.goto('/#/bureau/calendrier');
    await staff.page.getByRole('button', { name: 'AR', exact: true }).click();
    await expect(staff.page.locator('html')).toHaveAttribute('dir', 'rtl');
    await expect(staff.page.getByRole('heading', { name: 'التقويم الجامعي' })).toBeVisible();
    await staff.page.getByRole('button', { name: 'EN', exact: true }).click();
    await expect(staff.page.getByRole('heading', { name: 'Academic calendar' })).toBeVisible();
    await staff.page.getByRole('button', { name: 'FR', exact: true }).click();
    await staff.page.locator('#calendar-year').selectOption(reference(904));
    await staff.page.locator('#calendar-name').fill('Local academic year');
    await staff.page.getByRole('button', { name: 'Enregistrer', exact: true }).click();
    await confirm(staff.page, 'Enregistrer');
    await expect(staff.page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
    await expect(staff.page.locator('#calendar-year option:checked')).toHaveText('Local academic year');
    await expect(mobile.page.getByText('Couverture indisponible', { exact: true })).toBeVisible();
    expect(await mobile.page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390);
    await mobile.page.goto('/#/bureau/candidatures');
    await expect(mobile.page.getByRole('heading', { name: /accès.*restreint/i })).toBeVisible();
    await mobile.page.goto('/#/membre/adhesion');
    await approveApplication(staff.page, await applyMembership(mobile.page, 904, 'Demander une adhésion'));
    await mobile.page.reload();
    await expect(mobile.page.getByText('Couverture insuffisante', { exact: true })).toBeVisible();
    await approveApplication(staff.page, await applyMembership(mobile.page, 3502, 'Renouveler mon adhésion'));
    await mobile.page.reload();
    await expect(mobile.page.getByText('Membership fixture 3502 · Planifiée', { exact: true })).toBeVisible();
    await expect(mobile.page.getByText('Couverture insuffisante', { exact: true })).toBeVisible();
    await mobile.page.screenshot({ path: info.outputPath('membership-mobile.png'), fullPage: true });
    await staff.page.screenshot({ path: info.outputPath('membership-review-desktop.png'), fullPage: true });
    await staff.context.close();
    await mobile.context.close();
  });

  test('privacy intake, withdrawal and independent approval stay separate from access revocation', async ({ browser }, info) => {
    const owner = await signedIn(browser, 319, '/membre/compte', { width: 390, height: 844 });
    const reviewer = await signedIn(browser, 320, '/bureau/confidentialite');
    const submit = async () => {
      await owner.page.getByRole('button', { name: 'Demander la suppression du compte' }).click();
      await confirm(owner.page, 'Demander la suppression du compte');
      await expect(owner.page.getByText('En attente', { exact: true })).toBeVisible();
    };
    await submit();
    await owner.page.locator('summary').filter({ hasText: 'Retirer la demande' }).click();
    await owner.page.getByRole('textbox', { name: 'Motif', exact: true }).fill('Retrait avant examen');
    await owner.page.getByRole('button', { name: 'Retirer la demande' }).click();
    await confirm(owner.page, 'Retirer la demande');
    await expect(owner.page.getByText('Retirée', { exact: true })).toBeVisible();
    await submit();
    await reviewer.page.reload();
    await reviewer.page.getByRole('button', { name: 'Ouvrir le dossier' }).first().click();
    await reviewer.page.locator('#privacy-outcome').selectOption('approve');
    await reviewer.page.locator('#privacy-reason').fill('Demande recevable. Traitement en attente.');
    await reviewer.page.getByRole('button', { name: 'Confirmer l’action' }).click();
    await confirm(reviewer.page, 'Approuver');
    await expect(reviewer.page.getByText('Approuvée · traitement en attente de règles autorisées').first()).toBeVisible();
    await owner.page.reload();
    await expect(owner.page.getByText('Approuvée · traitement en attente de règles autorisées')).toBeVisible();
    await expect(owner.page.getByRole('button', { name: 'Retirer la demande' })).toHaveCount(0);
    await owner.page.goto('/#/membre/profil');
    await expect(owner.page.getByRole('heading', { name: 'Mon profil' })).toBeVisible();
    await reviewer.page.screenshot({ path: info.outputPath('privacy-review-desktop.png'), fullPage: true });
    await reviewer.context.close();
    await owner.context.close();
  });

  test('authorized standing changes cut off an existing browser session', async ({ browser }) => {
    const owner = await signedIn(browser, 319, '/membre/profil');
    const operator = await signedIn(browser, 321, `/bureau/comptes/${reference(5319)}`);
    const change = async (status, title) => {
      await operator.page.locator('#transition-kind').selectOption(status);
      await operator.page.locator('#transition-reason').fill(`Examen local ${status}`);
      await operator.page.getByRole('button', { name: 'Confirmer l’action' }).click();
      await confirm(operator.page, title);
      await expect(operator.page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
    };
    await change('suspended', 'Suspendre le compte');
    await owner.page.reload();
    await expect(owner.page.getByRole('alert')).toContainText('suspendu');
    await change('active', 'Réactiver le compte');
    await owner.page.reload();
    await expect(owner.page.getByRole('heading', { name: 'Mon profil' })).toBeVisible();
    await change('revoked', 'Révoquer l’accès au compte');
    await expect(operator.page.locator('#transition-kind')).toHaveCount(0);
    await owner.page.reload();
    await expect(owner.page.getByRole('alert')).toContainText('révoqué');
    await operator.context.close();
    await owner.context.close();
  });

  test('legacy journal and club settings offer no simulated actions', async ({ browser }) => {
    const { context, page } = await signedIn(browser, 4, '/bureau/activite');
    try {
      await expect(page.getByRole('heading', { name: 'Journal d’audit de gouvernance', level: 1 })).toBeVisible();
      await expect(page.getByRole('button', { name: /exporter/i })).toHaveCount(0);
      await page.goto('/#/bureau/calendrier');
      await page.locator('#calendar-year').selectOption(reference(904));
      await expect(page.locator('#calendar-name')).not.toHaveValue('');
      await page.getByRole('button', { name: 'Enregistrer', exact: true }).click();
      await confirm(page, 'Enregistrer');
      await expect(page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
      await page.goto('/#/bureau/activite');
      const journal = page.waitForResponse((response) => response.url().includes('/api/v1/governance/audit?'));
      await page.getByLabel('Type de ressource').fill('academic_year');
      await page.getByRole('button', { name: 'Appliquer les filtres' }).click();
      expect((await journal).status()).toBe(200);
      const downloading = page.waitForEvent('download');
      await page.getByRole('button', { name: 'Télécharger l’audit JSON' }).click();
      const download = await downloading;
      expect(download.suggestedFilename()).toBe('governance-audit.json');
      const exported = JSON.parse(await readFile(await download.path(), 'utf8'));
      expect(exported.items.every((item) => item.resource === 'academic_year' && item.reason === null)).toBeTruthy();
      expect(exported.items).toEqual(expect.arrayContaining([
        expect.objectContaining({ action: 'identity.membership.year_saved', resource_id: reference(904) }),
      ]));
      await page.goto('/#/bureau/parametres');
      await page.locator('header a[href="#/membre/profil"]').click();
      await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
      await expect(page.getByRole('main').getByText('fixture4@estin.dz', { exact: true }).first()).toBeVisible();
      await page.goto('/#/bureau/parametres');
      await expect(page.getByRole('heading', { name: 'Paramètres du club' })).toBeVisible();
      await expect(page.getByLabel('Nom officiel du club', { exact: false })).toBeVisible();
      await page.getByRole('main').getByRole('link', { name: 'Calendrier universitaire', exact: true }).click();
      await expect(page.getByRole('heading', { name: 'Calendrier universitaire' })).toBeVisible();
    } finally { await context.close(); }
  });

  test('directory scopes and a named term persist through protected mobile journeys', async ({ browser }) => {
    const staff = await signedIn(browser, 4, '/bureau/membres', { width: 390, height: 844 });
    const ordinary = await signedIn(browser, 1, '/bureau/activite');
    const accounts = await signedIn(browser, 321, '/bureau/membres');
    try {
      await expect(ordinary.page.getByRole('heading', { name: /accès.*restreint/i })).toBeVisible();
      await expect(staff.page.getByRole('heading', { name: 'Annuaire des membres', level: 1 })).toBeVisible();
      await staff.page.getByLabel('Statut d’adhésion').selectOption('true');
      const directoryResponse = staff.page.waitForResponse((response) => response.url().includes('active_membership=true'));
      await staff.page.getByRole('button', { name: 'Appliquer les filtres' }).click();
      const listing = await (await directoryResponse).json();
      expect(listing.items.length).toBeGreaterThan(0);
      expect(listing.items.every((item) => item.active_membership && !item.account_id)).toBeTruthy();
      await accounts.page.getByLabel('Rechercher par nom, numéro du club ou adresse institutionnelle exacte').fill('fixture318@estin.dz');
      await accounts.page.getByRole('button', { name: 'Appliquer les filtres' }).click();
      await accounts.page.getByRole('link', { name: 'Ouvrir ce compte', exact: true }).click();
      await expect(accounts.page).toHaveURL(new RegExp(`/bureau/comptes/${reference(5318)}$`));

      await staff.page.goto('/#/bureau/calendrier');
      await expect(staff.page.locator('#calendar-policy option[value="00000000-0000-4000-8000-000000003519"]')).toHaveText(/workspace-three.*synthetic-v3-unassigned/);
      await staff.page.locator('#calendar-year').selectOption(reference(3507));
      await expect(staff.page.getByText('Synthetic named term', { exact: true })).toBeVisible();
      const yearStart = await staff.page.locator('#starts_on').inputValue();
      const termEnd = new Date(Date.parse(`${yearStart}T00:00:00Z`) + 7 * 86_400_000).toISOString().slice(0, 10);
      await staff.page.locator('#term-label').fill('Période locale persistante');
      await staff.page.locator('#term-start').fill(yearStart);
      await staff.page.locator('#term-end').fill(termEnd);
      await staff.page.getByRole('button', { name: 'Ajouter une période' }).click();
      await confirm(staff.page, 'Ajouter une période');
      await expect(staff.page.getByText('Période locale persistante', { exact: true })).toBeVisible();
      await staff.page.reload();
      await staff.page.locator('#calendar-year').selectOption(reference(3507));
      await expect(staff.page.getByText('Période locale persistante', { exact: true })).toBeVisible();
      await staff.page.locator('#calendar-policy').selectOption(reference(3519));
      const savedPolicy = staff.page.waitForResponse((response) => response.request().method() === 'PUT'
        && response.url().endsWith(`/membership-years/${reference(3507)}`));
      await staff.page.getByRole('button', { name: 'Enregistrer', exact: true }).click();
      await confirm(staff.page, 'Enregistrer');
      expect(await (await savedPolicy).json()).toMatchObject({ terms_version: 'synthetic-v3-unassigned' });
      await staff.page.getByRole('button', { name: 'AR', exact: true }).click();
      await expect(staff.page.locator('html')).toHaveAttribute('dir', 'rtl');
      await expect(staff.page.getByRole('heading', { name: 'الفترات الجامعية المسماة' })).toBeVisible();
      expect(await staff.page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390);
      const french = staff.page.waitForResponse((response) => response.url().endsWith('/api/v1/me/profile')
        && response.request().method() === 'PATCH' && response.ok());
      await staff.page.getByRole('button', { name: 'FR', exact: true }).click();
      await french;
    } finally {
      await Promise.all([staff.context.close(), ordinary.context.close(), accounts.context.close()]);
    }
  });

  test('confirmed users provide the original identifier before gaining application access', async ({ browser }) => {
    const { page, context } = await signedIn(browser, 421, '/membre/profil', { width: 390, height: 844 });
    try {
      await expect(page.getByRole('heading', { name: 'Mon profil' })).toHaveCount(0);
      await page.getByRole('link', { name: 'Terminer l’inscription' }).click();
      const field = page.getByLabel('Matricule ESTIN');
      await field.fill('0000421/A');
      const enrolled = page.waitForResponse((response) => response.url().endsWith('/api/v1/me/onboarding')
        && response.request().method() === 'POST');
      await page.getByRole('button', { name: 'Terminer l’inscription' }).click();
      const response = await enrolled;
      expect(response.request().postDataJSON()).toEqual({ institutional_identifier: '0000421/A' });
      expect(await response.json()).toMatchObject({ availability: 'active', student_verified: false, active_membership: false });
      await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
      await page.reload();
      await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
      expect(await page.evaluate(() => JSON.stringify({ ...localStorage, ...sessionStorage }))).not.toContain('0000421/A');
    } finally { await context.close(); }
  });

  test('club name settings persist and same-terms policies expose distinct evidence', async ({ browser }) => {
    const { page, context } = await signedIn(browser, 4, '/bureau/parametres');
    const ordinary = await signedIn(browser, 1, '/bureau/parametres');
    try {
      await expect(ordinary.page.getByRole('heading', { name: /accès.*restreint/i })).toBeVisible();
      await page.getByRole('textbox', { name: 'Nom officiel du club' }).fill('Club synthétique · Révision initiale');
      await page.getByRole('button', { name: 'Enregistrer', exact: true }).click();
      await confirm(page, 'Enregistrer');
      await expect(page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
      await page.reload();
      await expect(page.getByRole('textbox', { name: 'Nom officiel du club' })).toHaveValue('Club synthétique · Révision initiale');
      await page.getByRole('main').getByRole('link', { name: 'Calendrier universitaire', exact: true }).click();
      const options = page.locator('#calendar-policy option').filter({ hasText: 'synthetic-v3-unassigned' });
      await expect(options).toHaveCount(2);
      await expect(options.filter({ hasText: 'workspace-three' })).toHaveCount(1);
      await expect(options.filter({ hasText: 'workspace-four' })).toHaveCount(1);
      await page.locator('#calendar-policy').selectOption(reference(3519));
      await expect(page.locator('#calendar-policy-evidence')).toContainText('Le justificatif supplémentaire est facultatif.');
      await page.locator('#calendar-policy').selectOption(reference(3520));
      await expect(page.locator('#calendar-policy-evidence')).toContainText('Provide the synthetic supplementary attestation');
      await expect(page.locator('#calendar-policy-evidence')).toContainText('Un justificatif supplémentaire est obligatoire.');
    } finally { await Promise.all([context.close(), ordinary.context.close()]); }
  });

  test('audit reasons survive export and the board overview uses only protected data', async ({ browser }) => {
    const { page, context } = await signedIn(browser, 4, '/bureau/activite');
    const tokens = JSON.parse(process.env.LDC_A7_SESSIONS);
    const api = `${process.env.LDC_A7_LIVE_API}/api/v1`;
    const headers = { Authorization: `Bearer ${tokens[4]}` };
    const reason = 'Motif de révocation destiné au journal';
    try {
      const assigned = await page.request.post(`${api}/role-grants`, { headers, data: {
        idempotency_key: randomUUID(), person_id: reference(106), role_id: 'synthetic_events', reason: 'Attribution de contrôle',
      } });
      expect(assigned.ok()).toBeTruthy();
      const role = await assigned.json();
      const revoked = await page.request.post(`${api}/role-grants/${role.id}/revocations`, { headers, data: {
        idempotency_key: randomUUID(), reason,
      } });
      expect(revoked.ok()).toBeTruthy();
      await page.getByLabel('Opération', { exact: true }).fill('identity.governance.role_revoked');
      await page.getByRole('button', { name: 'Appliquer les filtres' }).click();
      await expect(page.getByText(reason, { exact: true })).toBeVisible();
      const downloading = page.waitForEvent('download');
      await page.getByRole('button', { name: 'Télécharger l’audit JSON' }).click();
      const exported = JSON.parse(await readFile(await (await downloading).path(), 'utf8'));
      expect(exported.items).toEqual(expect.arrayContaining([
        expect.objectContaining({ resource_id: role.id, reason }),
      ]));

      const directory = page.waitForResponse((res) => res.url().endsWith('/api/v1/membership-directory?active_membership=true'));
      const queue = page.waitForResponse((res) => res.url().endsWith('/api/v1/membership-requests/review-queue'));
      await page.goto('/#/bureau');
      const members = await (await directory).json();
      expect((await queue).ok()).toBeTruthy();
      await expect(page.getByRole('heading', { name: 'Vue d’ensemble du bureau' })).toBeVisible();
      await expect(page.getByRole('heading', { name: 'Membres actifs dans l’annuaire' }).locator('..')
        .getByText(String(members.items.length) + (members.next_after ? '+' : ''), { exact: true })).toBeVisible();
      await expect(page.getByText('Nadia Ait joined the club')).toHaveCount(0);
      await page.goto('/#/bureau/rapport');
      await expect(page.getByText(/reste indisponible en attendant/)).toBeVisible();
      await expect(page.getByRole('button', { name: /exporter en PDF/i })).toHaveCount(0);
      await page.goto('/#/membre');
      await expect(page.getByRole('heading', { name: 'Activité du club', exact: true })).toBeVisible();
      await expect(page.getByRole('definition').filter({ hasText: /^Active$/ })).toHaveCount(1);
      await expect(page.getByText('Sortie Lac Noir', { exact: false })).toHaveCount(0);
      await expect(page.getByRole('link', { name: 'Afficher mon QR' })).toHaveCount(0);
    } finally { await context.close(); }
  });

  test('privacy confirmation restores focus and the real profile saves language on mobile', async ({ browser }) => {
    const { context, page } = await signedIn(browser, 318, '/membre/compte', { width: 320, height: 844 });
    let writes = 0;
    page.on('request', (request) => {
      if (request.method() === 'POST' && request.url().endsWith('/api/v1/me/privacy-requests')) writes++;
    });
    try {
      for (const width of [320, 390, 430]) {
        await page.setViewportSize({ width, height: 844 });
        const trigger = page.getByRole('button', { name: 'Demander la suppression du compte' });
        const dialog = page.getByRole('dialog', { name: 'Demander la suppression du compte' });
        await trigger.focus();
        await page.keyboard.press('Enter');
        const cancel = dialog.getByRole('button', { name: 'Annuler', exact: true });
        await expect(cancel).toBeFocused();
        await page.keyboard.press('Tab');
        await expect(dialog.getByRole('button', { name: 'Confirmer l’action' })).toBeFocused();
        await page.keyboard.press('Escape');
        await expect(dialog).toHaveCount(0);
        await expect(trigger).toBeFocused();
        await page.keyboard.press('Enter');
        await expect(cancel).toBeFocused();
        await page.keyboard.press('Enter');
        await expect(trigger).toBeFocused();
        await expect(page.getByRole('button', { name: 'AR', exact: true })).toBeVisible();
        expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);
      }
      expect(writes).toBe(0);
      await page.goto('/#/membre/parametres');
      await page.setViewportSize({ width: 320, height: 844 });
      const save = page.waitForResponse((response) => response.request().method() === 'PATCH' && response.url().endsWith('/api/v1/me/profile'));
      await page.getByRole('main').getByRole('button', { name: 'AR', exact: true }).click();
      const response = await save;
      expect(response.ok()).toBeTruthy();
      expect(response.request().postDataJSON()).toEqual({ expected_revision: expect.any(Number), preferred_language_code: 'ar' });
      await expect(page.getByRole('status')).toHaveText('تم حفظ اللغة المفضلة.');
      await page.reload();
      await expect(page.getByRole('heading', { name: 'الإعدادات' })).toBeVisible();
      await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
      expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320);
    } finally { await context.close(); }
  });

  test('calendar uses the same Algiers input in both browser zones and preserves timestamp precision', async ({ browser }) => {
    const algiers = await signedIn(browser, 4, '/bureau/calendrier', undefined, 'Africa/Algiers');
    const losAngeles = await signedIn(browser, 4, '/bureau/calendrier', undefined, 'America/Los_Angeles');
    try {
      for (const { page } of [algiers, losAngeles]) {
        const read = page.waitForResponse((response) => response.request().method() === 'GET'
          && response.url().endsWith(`/api/v1/membership-years/${reference(904)}`));
        await page.locator('#calendar-year').selectOption(reference(904));
        const year = await (await read).json();
        const opening = page.locator('#applications_open');
        await expect(opening).not.toHaveValue('');
        expect(new Date(`${await opening.inputValue()}Z`).toISOString()).toBe(`${clubDateTime(year.applications_open)}Z`);
        const roundTrip = await page.evaluate(async () => {
          const { clubDateTime, timestamp } = await import('/src/pages/Identity/clubCalendar.js');
          const original = '2039-12-31T23:15:23.123456Z';
          return [timestamp('2040-01-01T00:15:23.123'), clubDateTime(original), timestamp(clubDateTime(original), original)];
        });
        expect(roundTrip).toEqual(['2039-12-31T23:15:23.123Z', '2040-01-01T00:15:23.123', '2039-12-31T23:15:23.123456Z']);
        const save = page.waitForResponse((response) => response.request().method() === 'PUT'
          && response.url().endsWith(`/api/v1/membership-years/${reference(904)}`));
        await page.getByRole('button', { name: 'Enregistrer', exact: true }).click();
        await confirm(page, 'Enregistrer');
        const response = await save;
        expect(response.ok()).toBeTruthy();
        expect(response.request().postDataJSON()).toMatchObject({
          expected_revision: year.revision, applications_open: year.applications_open,
          applications_close: year.applications_close, late_opening: year.late_opening, late_closing: year.late_closing,
        });
      }
    } finally {
      await algiers.context.close();
      await losAngeles.context.close();
    }
  });

  test('governance uses live grants and an exact-date handover without exposing publication tools', async ({ browser }, info) => {
    test.setTimeout(65_000);
    const president = await signedIn(browser, 4, '/membre/gouvernance');
    const nominee = await signedIn(browser, 6, '/membre/gouvernance', { width: 430, height: 875 });
    const selectTarget = async (card, purpose, field) => {
      const section = president.page.getByRole('heading', { name: card, exact: true }).locator('..');
      const response = president.page.waitForResponse((candidate) => candidate.url().includes(`purpose=${purpose}`));
      await section.locator('summary').filter({ hasText: 'Annuaire des membres' }).click();
      const list = (await (await response).json()).items;
      const target = list.find((item) => item.id === reference(106));
      expect(target).toBeTruthy();
      const label = target.display_name || target.permanent_number || target.id;
      await section.getByRole('listitem').filter({ hasText: label })
        .getByRole('button', { name: 'Sélectionner cette personne' }).click();
      await expect(president.page.locator(field)).toHaveValue(reference(106));
    };
    await selectTarget('Attribuer un rôle', 'role', '#role-person');
    await president.page.locator('#role-id').selectOption('synthetic_events');
    await president.page.locator('#grant-reason').fill('Exercice synthétique');
    await president.page.getByRole('button', { name: 'Attribuer un rôle' }).click();
    await confirm(president.page, 'Attribuer un rôle');
    await expect(president.page.getByText('Action enregistrée.', { exact: true })).toBeVisible();
    await nominee.page.reload();
    await expect(nominee.page.getByText('Synthetic events coordinator · Dans la période d’attribution')).toBeVisible();
    const granted = president.page.getByRole('listitem').filter({ hasText: 'Synthetic events coordinator · Dans la période d’attribution' });
    await granted.locator('summary').filter({ hasText: 'Révoquer le rôle' }).click();
    await granted.getByRole('textbox', { name: 'Motif', exact: true }).fill('Fin de l’exercice');
    await granted.getByRole('button', { name: 'Révoquer le rôle' }).click();
    await confirm(president.page, 'Révoquer le rôle');
    await expect(president.page.getByText(/Synthetic events coordinator · Révoqué/).last()).toBeVisible();

    await selectTarget('Proposer un successeur', 'nomination', '#nominee');
    await president.page.locator('#nomination-reason').fill('Passation synthétique');
    const start = Date.now() + 12_000;
    const local = (time) => clubDateTime(time).slice(0, 19);
    await president.page.locator('#mandate-start').fill(local(start));
    await president.page.locator('#offer-cutoff').fill(local(start + 22_000));
    await president.page.locator('#mandate-end').fill(local(start + 27_000));
    const offerResponse = president.page.waitForResponse((response) => /\/api\/v1\/succession-requests$/.test(response.url())
      && response.request().method() === 'POST');
    await president.page.getByRole('button', { name: 'Proposer un successeur' }).click();
    await confirm(president.page, 'Proposer un successeur');
    const offer = await (await offerResponse).json();
    expect(offer.status).toBe('pending');
    await nominee.page.reload();
    await nominee.page.getByRole('heading', { name: 'Offres de succession' }).locator('..')
      .getByRole('button', { name: 'Ouvrir', exact: true }).first().click();
    await nominee.page.getByRole('button', { name: 'Accepter ce mandat' }).click();
    await confirm(nominee.page, 'Accepter ce mandat');
    await expect(nominee.page.getByRole('button', { name: 'Confirmer la passation' })).toBeVisible({ timeout: 16000 });
    await nominee.page.getByRole('button', { name: 'Confirmer la passation' }).click();
    await confirm(nominee.page, 'Confirmer la passation');
    await expect(nominee.page.getByRole('button', { name: 'Confirmer la passation' })).toHaveCount(0);
    await president.page.getByRole('button', { name: 'Vérifier le statut' }).click();
    await president.page.getByRole('button', { name: 'Installer le successeur' }).click();
    await confirm(president.page, 'Installer le successeur');
    await expect(president.page.getByRole('status').filter({ hasText: /^Installé$/ })).toBeVisible();
    await president.page.screenshot({ path: info.outputPath('governance-handover-desktop.png'), fullPage: true });
    const expiresIn = Math.max(0, start + 27_000 - Date.now() + 250);
    await new Promise((resolve) => setTimeout(resolve, expiresIn));
    await nominee.page.reload();
    await expect(nominee.page.getByRole('heading', { name: 'Catalogue des rôles' })).toBeVisible();
    await expect(nominee.page.getByRole('heading', { name: 'Attribuer un rôle' })).toHaveCount(0);
    await nominee.context.close();
    await president.context.close();
  });
});
