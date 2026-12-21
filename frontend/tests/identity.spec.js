import { expect, test } from '@playwright/test';

const studentEmail = 'student@estin.dz';
const userId = '00000000-0000-4000-8000-000000000125';
const secondEmail = 'another.student@estin.dz';
const sampleCase = { id: '00000000-0000-4000-8000-000000000395', status: 'pending', submitted_identifier: '00125',
  submitted_at: '2026-01-02T10:00:00Z', evidence_description: 'Justificatif synthétique' };
const reviewPermission = { permission: 'identity.verification.review', operation: 'review', scope: 'student_verification' };

async function mockIdentity(page, options = {}) {
  await page.addInitScript(() => {
    if (!localStorage.getItem('ldc-public-language')) localStorage.setItem('ldc-public-language', 'fr');
  });
  let accountBound = !options.newEnrollment;
  let enrollmentIdentifier = null;
  let refreshCount = 0;
  let passwordUpdated = false;
  let providerLogout = false;
  let confirmationSent = false;
  let recoverySent = false;
  let aal2 = false;
  let decision = '';
  let submitted = null;
  const factorsByAccount = new Map();
  const setupSecret = 'SYNTHETICSETUPKEY';
  const sentKeys = new Set();
  const blankProfile = { preferred_name: null, biography: null, profile_contact: null, preferred_language_code: null, revision: 1 };
  const profiles = new Map([[studentEmail, blankProfile], [secondEmail, { ...blankProfile, preferred_name: 'Deuxième profil' }]]);
  let user = {
    id: userId, email: studentEmail, email_confirmed_at: '2026-01-01T00:00:00Z', aud: 'authenticated',
    factors: options.board ? [{ id: 'factor-id', factor_type: 'totp', status: 'verified' }] : [],
  };
  const session = () => {
    const expiry = Math.floor(Date.now() / 1000) + 3600;
    const token = btoa('{}').replaceAll('=', '') + '.' + btoa(JSON.stringify({ exp: expiry, sub: user.id, aal: aal2 ? 'aal2' : 'aal1' })).replaceAll('=', '') + '.signature';
    return { access_token: token, refresh_token: 'refresh-fixture', token_type: 'bearer', expires_in: 3600, expires_at: expiry, user };
  };
  const account = () => ({
    availability: options.availability || (accountBound ? 'active' : 'unbound'),
    person_id: user.id, institutional_email_verified: true, student_verified: decision === 'verified',
    club_identity: Boolean(options.member), active_membership: Boolean(options.member), dues_satisfied: null,
    permissions: options.board && aal2 ? [reviewPermission] : [],
    management_available: Boolean(options.board && aal2),
    review_mfa_required: Boolean(options.board && !aal2),
  });

  await page.route('https://auth.fixture.invalid/auth/v1/**', async (route) => {
    const request = route.request();
    const url = new URL(request.url());
    const body = request.postDataJSON() || {};
    const headers = {
      'access-control-allow-origin': '*',
      'access-control-allow-methods': 'GET,POST,PUT,DELETE,OPTIONS',
      'access-control-allow-headers': '*',
      'access-control-expose-headers': 'x-supabase-api-version',
      'x-supabase-api-version': '2024-01-01',
    };
    const send = (json, status = 200) => route.fulfill({ json, status, headers });
    if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers });
    if (url.pathname.endsWith('/signup')) {
      confirmationSent = Boolean(body.code_challenge) && url.searchParams.get('redirect_to')?.endsWith('?auth=confirm');
      return send({ user: { ...user, email_confirmed_at: null } });
    }
    if (url.pathname.endsWith('/recover')) {
      recoverySent = Boolean(body.code_challenge) && url.searchParams.get('redirect_to')?.endsWith('?auth=recovery');
      if (body.email === secondEmail) return send({ code: 'user_not_found', msg: 'Synthetic unknown user' }, 404);
      return send({});
    }
    if (url.pathname.endsWith('/token')) {
      if (body.email === secondEmail) {
        factorsByAccount.set(user.email, user.factors);
        user = { ...user, id: '00000000-0000-4000-8000-000000000126', email: secondEmail };
        user.factors = factorsByAccount.get(secondEmail) || [];
      } else if (body.email === studentEmail) {
        factorsByAccount.set(user.email, user.factors);
        user = { ...user, id: userId, email: studentEmail };
        user.factors = factorsByAccount.get(studentEmail) || [];
      }
      if (url.searchParams.get('grant_type') === 'refresh_token') refreshCount += 1;
      if (url.searchParams.get('grant_type') === 'pkce') {
        expect(body.auth_code).toBe('synthetic-one-time-code');
        expect(body.code_verifier).toBeTruthy();
      }
      return send(session());
    }
    if (url.pathname.endsWith('/user')) {
      if (request.method() === 'PUT') passwordUpdated = body.password === 'NewPassword-2026';
      return send(user);
    }
    if (options.enrollment && url.pathname.endsWith('/factors') && request.method() === 'POST') {
      expect(body.factor_type).toBe('totp');
      const id = crypto.randomUUID();
      user.factors = [...user.factors, { id, factor_type: 'totp', status: 'unverified' }];
      return send({ id, type: 'totp', totp: { secret: setupSecret,
        qr_code: '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"></svg>' } });
    }
    if (options.enrollment && request.method() === 'DELETE' && url.pathname.includes('/factors/')) {
      const id = url.pathname.split('/').at(-1);
      expect(user.factors.some((factor) => factor.id === id && factor.status === 'unverified')).toBeTruthy();
      user.factors = user.factors.filter((factor) => factor.id !== id);
      return send({ id });
    }
    if (url.pathname.endsWith('/challenge')) return send({ id: 'challenge-id', type: 'totp', expires_at: 1800000000 });
    if (url.pathname.endsWith('/verify')) {
      if (options.enrollment) {
        if (body.code !== '123456') return send({ code: 'mfa_verification_failed', msg: 'Incorrect fixture code' }, 422);
        const id = url.pathname.split('/').at(-2);
        user.factors = user.factors.map((factor) => factor.id === id ? { ...factor, status: 'verified' } : factor);
      }
      expect(body.code).toBe('123456');
      aal2 = true;
      return send(session());
    }
    if (url.pathname.endsWith('/logout')) {
      providerLogout = true;
      return route.fulfill({ status: 204, headers });
    }
    return send({ code: 'test_unexpected' }, 400);
  });

  await page.route('**/api/v1/**', async (route) => {
    const request = route.request();
    const url = new URL(request.url());
    const path = url.pathname.replace('/api/v1', '');
    const send = (json, status = 200) => route.fulfill({ json, status });
    if (!request.headers().authorization?.startsWith('Bearer ')) return send({ error: { code: 'unauthenticated' } }, 401);
    if (path === '/me/onboarding') {
      enrollmentIdentifier = request.postDataJSON()?.institutional_identifier;
      if (!enrollmentIdentifier) return send({ error: { code: 'identifier_required' } }, 422);
      accountBound = true;
      return send(account());
    }
    if (path === '/me/account') return send(account());
    if (path === '/me/profile') {
      if (options.refresh && refreshCount === 0) return send({ error: { code: 'unauthenticated' } }, 401);
      const profile = profiles.get(user.email);
      if (request.method() === 'PATCH') {
        const { expected_revision, ...changes } = request.postDataJSON();
        expect(expected_revision).toBe(profile.revision);
        const updated = { ...profile, ...changes, revision: profile.revision + 1 };
        profiles.set(user.email, updated);
        return send(updated);
      }
      return send(profile);
    }
    if (path === '/verification-requests/options') return send({
      programs: [{ id: userId, label: 'Filière de test' }],
      study_levels: [{ id: userId, label: 'Niveau de test' }],
    });
    if (path === '/me/student-identifiers') return send({ items: [] });
    if (path === '/verification-requests/review-queue') {
      expect(aal2).toBe(true);
      return send({ items: decision ? [] : [sampleCase] });
    }
    if (path.endsWith('/decisions')) {
      expect(aal2).toBe(true);
      const body = request.postDataJSON();
      expect(body.idempotency_key).toBeTruthy();
      expect(body.finding_basis).toBe('Motif synthétique');
      decision = body.finding;
      return send({ ...sampleCase, status: decision, finding_basis: body.finding_basis });
    }
    if (path.endsWith('/withdrawals')) {
      submitted = { ...submitted, status: 'withdrawn' };
      return send(submitted);
    }
    if (path === '/verification-requests') {
      if (request.method() === 'POST') {
        const body = request.postDataJSON();
        expect(body.idempotency_key).toBeTruthy();
        expect(sentKeys.has(body.idempotency_key)).toBe(false);
        sentKeys.add(body.idempotency_key);
        submitted = { ...sampleCase, ...body };
        return send(submitted);
      }
      return send({ items: submitted ? [submitted] : [] });
    }
    return send({ error: { code: 'not_found' } }, 404);
  });

  return {
    confirmationSent: () => confirmationSent, recoverySent: () => recoverySent,
    refreshCount: () => refreshCount, passwordUpdated: () => passwordUpdated,
    providerLogout: () => providerLogout, decision: () => decision,
    enrollmentIdentifier: () => enrollmentIdentifier,
  };
}

test('authenticator setup can recover from reload, cancel and verify without carrying setup secrets across accounts', async ({ page }) => {
  await mockIdentity(page, { enrollment: true });
  await page.setViewportSize({ width: 320, height: 740 });
  const signIn = async (email) => {
    await page.goto('/#/connexion');
    await page.getByLabel('Adresse e-mail ESTIN').fill(email);
    await page.getByLabel('Mot de passe', { exact: true }).fill('SecurePassword-2026');
    await page.getByRole('button', { name: 'Se connecter', exact: true }).click();
    await expect(page).not.toHaveURL(/connexion/);
    await page.goto('/#/membre/securite');
  };
  await signIn(studentEmail);
  const add = page.getByRole('button', { name: 'Configurer une application d’authentification' });
  const discard = page.getByRole('button', { name: 'Supprimer la configuration inachevée' });
  await add.click();
  await expect(page.getByText('Afficher la clé de configuration')).toBeVisible();
  const storage = await page.evaluate(() => JSON.stringify({ ...localStorage, ...sessionStorage }));
  expect(storage).not.toContain('SYNTHETICSETUPKEY');
  await page.reload();
  await expect(page.getByText('Configuration inachevée', { exact: true })).toBeVisible();
  await discard.click();
  await page.keyboard.press('Escape');
  await expect(discard).toBeFocused();
  await discard.click();
  await page.getByRole('dialog').getByRole('button', { name: 'Confirmer l’action' }).click();
  await add.click();
  const code = page.getByLabel('Code d’authentification');
  const verify = page.getByRole('button', { name: 'Confirmer l’authentificateur' });
  await code.fill('000000');
  await verify.click();
  await expect(page.getByRole('alert')).toBeVisible();
  await expect(code).toBeEmpty();
  await code.fill('123456');
  await verify.click();
  await expect(page.getByText('Vérifié', { exact: true })).toBeVisible();
  await expect(discard).toHaveCount(0);
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320);
  await page.goto('/#/membre/compte');
  await page.getByRole('main').getByRole('button', { name: 'Se déconnecter', exact: true }).click();
  await signIn(secondEmail);
  await expect(add).toBeVisible();
  await expect(page.getByText('Vérifié', { exact: true })).toHaveCount(0);
});

async function login(page, email = studentEmail) {
  await page.goto('/#/connexion');
  await page.getByLabel('Adresse e-mail ESTIN').fill(email);
  await page.getByLabel('Mot de passe').fill('SyntheticPassword-2026');
  await page.getByRole('button', { name: 'Se connecter' }).click();
}

test('signup rejects a lookalike domain and requires the confirmation callback', async ({ page }) => {
  const mock = await mockIdentity(page, { newEnrollment: true });
  await page.goto('/#/inscription');
  await page.getByLabel('Adresse e-mail ESTIN').fill('student@estin.dz.invalid');
  await page.getByLabel('Mot de passe').fill('SyntheticPassword-2026');
  await page.getByRole('button', { name: 'Créer un compte' }).click();
  await expect(page.getByRole('alert')).toContainText('@estin.dz');
  expect(mock.confirmationSent()).toBe(false);
  await page.getByLabel('Adresse e-mail ESTIN').fill(studentEmail);
  await page.getByRole('button', { name: 'Créer un compte' }).click();
  await expect(page.getByRole('status')).toContainText('lien de confirmation');
  expect(mock.confirmationSent()).toBe(true);
  await page.goto('/?auth=confirm&code=synthetic-one-time-code');
  await expect(page).toHaveURL(/\/#\/verification-email$/);
  await expect(page.getByRole('status')).toContainText('adresse e-mail institutionnelle est confirmée');
  const identifier = page.getByLabel('Matricule ESTIN');
  await expect(identifier).toBeVisible();
  await page.getByRole('button', { name: 'Terminer l’inscription' }).click();
  expect(mock.enrollmentIdentifier()).toBeNull();
  await identifier.fill('000125/A');
  await page.getByRole('button', { name: 'Terminer l’inscription' }).click();
  await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
  expect(mock.enrollmentIdentifier()).toBe('000125/A');
});

test('password recovery requires a PKCE callback and signs out after a reset', async ({ page }) => {
  const mock = await mockIdentity(page);
  await page.goto('/#/reinitialiser-mot-de-passe');
  await expect(page.getByRole('alert')).toContainText('lien est invalide');
  await page.getByRole('link', { name: 'Envoyer un lien de réinitialisation' }).click();
  await page.getByLabel('Adresse e-mail ESTIN').fill(studentEmail);
  await page.getByRole('button', { name: 'Envoyer un lien de réinitialisation' }).click();
  await expect(page.getByRole('status')).toContainText('un lien de récupération');
  expect(mock.recoverySent()).toBe(true);
  await page.goto('/?auth=recovery&code=synthetic-one-time-code');
  await expect(page).toHaveURL(/\/#\/reinitialiser-mot-de-passe$/);
  await page.getByLabel('Nouveau mot de passe').fill('NewPassword-2026');
  await page.getByRole('button', { name: 'Définir le nouveau mot de passe' }).click();
  await expect(page.getByRole('status')).toContainText('Mot de passe mis à jour');
  expect(mock.passwordUpdated()).toBe(true);
  expect(mock.providerLogout()).toBe(true);
  await page.goto('/?auth=recovery&code=synthetic-one-time-code');
  await expect(page.getByRole('alert')).toContainText('lien est invalide');
  await expect(page.getByLabel('Nouveau mot de passe')).toHaveCount(0);
  await page.goto('/#/mot-de-passe-oublie');
  await page.getByLabel('Adresse e-mail ESTIN').fill(secondEmail);
  await page.getByRole('button', { name: 'Envoyer un lien de réinitialisation' }).click();
  await expect(page.getByRole('status')).toContainText('un lien de récupération');
});

test('profile refresh, editing, session restoration, identifier submission and logout', async ({ page }) => {
  const mock = await mockIdentity(page, { refresh: true });
  await page.goto('/#/membre/profil');
  await expect(page.getByRole('link', { name: 'Se connecter' })).toBeVisible();
  await login(page);
  await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
  await page.getByRole('button', { name: 'Modifier le profil' }).click();
  expect(mock.refreshCount()).toBe(1);
  await page.getByLabel('Nom d’usage').fill('Profil synthétique');
  await page.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByRole('status')).toContainText('Profil enregistré');
  await page.reload();
  await expect(page.getByRole('heading', { name: 'Profil synthétique' })).toBeVisible();
  await page.getByRole('button', { name: 'AR', exact: true }).click();
  await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(page.getByRole('heading', { name: 'ملفي الشخصي' })).toBeVisible();
  await page.getByRole('button', { name: 'EN', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'My profile' })).toBeVisible();
  await page.getByRole('button', { name: 'FR', exact: true }).click();
  await page.getByRole('link', { name: 'Vérification étudiante' }).click();
  await page.getByLabel('Matricule ESTIN').fill('00125');
  await page.getByLabel('Décris les justificatifs').fill('Justificatif synthétique');
  await page.getByLabel('Filière').selectOption(userId);
  await page.getByRole('button', { name: 'Soumettre au bureau' }).click();
  await expect(page.getByText('Demande transmise au bureau.')).toBeVisible();
  await expect(page.getByText('00125')).toBeVisible();
  await page.getByRole('button', { name: 'Retirer la demande' }).click();
  await expect(page.getByText('Demande retirée.')).toBeVisible();
  await page.getByLabel('Matricule ESTIN').fill('00125');
  await page.getByLabel('Décris les justificatifs').fill('Justificatif synthétique');
  await page.getByLabel('Filière').selectOption(userId);
  await page.getByRole('button', { name: 'Soumettre au bureau' }).click();
  await expect(page.getByText('Demande transmise au bureau.')).toBeVisible();
  await page.goto('/#/membre/profil');
  await page.getByRole('button', { name: 'Se déconnecter' }).click();
  await expect(page.getByRole('link', { name: 'Se connecter' })).toBeVisible();
  expect(mock.providerLogout()).toBe(true);
});

test('switching accounts in the same browser clears the previous profile', async ({ page }) => {
  await mockIdentity(page);
  await login(page);
  await page.getByRole('button', { name: 'Modifier le profil' }).click();
  await page.getByLabel('Nom d’usage').fill('Premier profil privé');
  await page.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByRole('heading', { name: 'Premier profil privé' })).toBeVisible();
  await page.getByRole('button', { name: 'Se déconnecter' }).click();
  await expect(page.getByRole('link', { name: 'Se connecter' })).toBeVisible();
  await login(page, secondEmail);
  await expect(page.getByRole('heading', { name: 'Deuxième profil' })).toBeVisible();
  await page.reload();
  await expect(page.getByRole('heading', { name: 'Deuxième profil' })).toBeVisible();
  await expect(page.getByText('Premier profil privé')).toHaveCount(0);
});

test('board review uses an enrolled MFA factor and records a decision', async ({ page }) => {
  const mock = await mockIdentity(page, { board: true });
  await login(page);
  await page.getByRole('link', { name: 'Examen des vérifications étudiantes' }).click();
  await page.getByLabel('Code d’authentification').fill('123456');
  await page.getByRole('button', { name: 'Valider le code d’authentification' }).click();
  await expect(page.getByRole('heading', { name: '00125' })).toBeVisible();
  await page.getByLabel('Justification de la décision').fill('Motif synthétique');
  await page.getByRole('button', { name: 'Refuser' }).click();
  await expect(page.getByText('Décision enregistrée.')).toBeVisible();
  expect(mock.decision()).toBe('rejected');
});

test('suspended account is kept outside protected routes', async ({ page }) => {
  await mockIdentity(page, { availability: 'suspended' });
  await login(page);
  await expect(page.getByRole('alert')).toContainText('compte est suspendu');
  await page.goto('/#/membre/profil');
  await expect(page.getByRole('alert')).toContainText('compte est suspendu');
  await expect(page.getByRole('heading', { name: 'Mon profil' })).toHaveCount(0);
});

test('public privacy explains pending policy and offers a mobile locale selector', async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 850 });
  await page.goto('/#/confidentialite');
  await expect(page.locator('html')).toHaveAttribute('lang', 'en');
  await expect(page.getByRole('heading', { name: 'Privacy requests' })).toBeVisible();
  await expect(page.getByText(/institutional approval is still required/i)).toBeVisible();
  await expect(page.getByText(/withdraw a request while it is pending/i)).toBeVisible();
  await expect(page.getByRole('link', { name: 'Open Account and privacy' })).toHaveAttribute('href', '#/membre/compte');
  await expect(page.locator('main').getByText(/24 months|7 working days/i)).toHaveCount(0);
  await expect(page.locator('main a[href^="mailto:"]')).toHaveCount(0);
  await page.getByRole('button', { name: 'AR', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'طلبات الخصوصية' })).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
  await page.reload();
  await expect(page.locator('html')).toHaveAttribute('lang', 'ar');
  await page.getByRole('button', { name: 'FR', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'Demandes de confidentialité' })).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('dir', 'ltr');
});

test('guest and account language stay separate when users sign out and switch accounts', async ({ page }) => {
  await mockIdentity(page, { member: true });
  await login(page);
  await expect(page.getByRole('heading', { name: 'Mon profil', exact: true })).toBeVisible();
  await page.goto('/#/membre/parametres');
  const settings = page.getByRole('main').getByRole('group', { name: 'Langue de l’interface' });
  await settings.getByRole('button', { name: 'AR', exact: true }).click();
  await expect(page.getByRole('status')).toHaveText('تم حفظ اللغة المفضلة.');
  await page.reload();
  await expect(page.locator('html')).toHaveAttribute('lang', 'ar');
  await page.getByRole('main').getByRole('button', { name: 'تسجيل الخروج' }).click();
  await expect(page.locator('html')).toHaveAttribute('lang', 'fr');
  await login(page, secondEmail);
  await expect(page.getByRole('heading', { name: 'Deuxième profil' })).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('dir', 'ltr');
  await page.getByRole('button', { name: 'Se déconnecter' }).click();
  await login(page, studentEmail);
  await expect(page.locator('html')).toHaveAttribute('lang', 'ar');
  await expect(page.getByRole('heading', { name: 'ملفي الشخصي' })).toBeVisible();
});
