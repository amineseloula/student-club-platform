import { createClient } from '@supabase/supabase-js';
import { createIdentityApi, IdentityError } from './identityApi.js';
import { createFinanceApi } from './financeApi.js';

const INSTITUTIONAL_EMAIL = /^[a-z0-9.!#$%&'*+/=?^_\x60{|}~-]{1,64}@estin\.dz$/i;
const STORAGE_KEY = 'ldc-auth-session';
const RECOVERY_KEY = 'ldc-auth-recovery';

export function institutionalEmail(input) {
  const email = input.trim().toLowerCase();
  if (!INSTITUTIONAL_EMAIL.test(email)) throw new IdentityError('institutional_email');
  return email;
}

function resultOf({ data, error }) {
  if (!error) return data;
  if (error.status >= 500 || error.status === 0) throw new IdentityError('unavailable');
  throw new IdentityError(error.code || 'auth_failed');
}

function setRecovery(browser, userId) {
  if (userId) browser.localStorage.setItem(RECOVERY_KEY, userId);
  else browser.localStorage.removeItem(RECOVERY_KEY);
}

export function createAuthService(auth, browser) {
  let callback;
  const client = () => {
    if (!auth) throw new IdentityError('configuration');
    return auth;
  };
  const isRecovery = (session) => Boolean(session && browser.localStorage.getItem(RECOVERY_KEY) === session.user.id);
  async function forMfaSubject(subject, operation) {
    const checkSubject = async () => {
      const session = resultOf(await client().getSession()).session;
      if (!subject || session?.user.id !== subject || isRecovery(session)) throw new IdentityError('unauthenticated');
    };
    await checkSubject();
    const data = resultOf(await operation(client().mfa));
    await checkSubject();
    return data;
  }
  const logout = async () => {
    resultOf(await client().signOut({ scope: 'local' }));
    setRecovery(browser, null);
  };

  const callbackUrl = (kind) => {
    const url = new URL(browser.location.pathname, browser.location.origin);
    url.searchParams.set('auth', kind);
    return url.toString();
  };

  async function consumeCallback() {
    const url = new URL(browser.location.href);
    const kind = url.searchParams.get('auth');
    if (!['confirm', 'recovery'].includes(kind)) return null;
    const code = url.searchParams.get('code');
    const providerError = url.searchParams.has('error') || url.searchParams.has('error_code');
    // The callback query is consumed once. The hash remains exclusively for application routing.
    for (const key of ['auth', 'code', 'error', 'error_code', 'error_description', 'flow_id']) url.searchParams.delete(key);
    url.hash = kind === 'confirm' ? '/verification-email' : '/reinitialiser-mot-de-passe';
    browser.history.replaceState(null, '', url);
    browser.dispatchEvent(new Event('hashchange'));
    if (!code || providerError) return { kind, error: 'invalid_link' };
    try {
      const data = resultOf(await client().exchangeCodeForSession(code));
      if (!data.session || (data.redirectType === 'recovery') !== (kind === 'recovery')) {
        await client().signOut({ scope: 'local' });
        return { kind, error: 'invalid_link' };
      }
      if (kind === 'recovery') setRecovery(browser, data.session.user.id);
      return { kind, session: data.session };
    } catch (error) {
      return { kind, error: error.code === 'unavailable' ? error.code : 'invalid_link' };
    }
  }

  return {
    initialize: () => callback ??= consumeCallback(),
    session: async () => resultOf(await client().getSession()).session,
    assurance: async () => resultOf(await client().mfa.getAuthenticatorAssuranceLevel()).currentLevel,
    subscribe: (notify) => auth?.onAuthStateChange(notify).data.subscription.unsubscribe ?? (() => {}),
    isRecovery,
    markRecovery: (session) => setRecovery(browser, session.user.id),
    async login(email, password) {
      const data = resultOf(await client().signInWithPassword({ email: institutionalEmail(email), password }));
      if (!data.session) throw new IdentityError('auth_failed');
      setRecovery(browser, null);
      return data.session;
    },
    async signup(email, password) {
      const data = resultOf(await client().signUp({
        email: institutionalEmail(email), password, options: { emailRedirectTo: callbackUrl('confirm') },
      }));
      if (data.session) {
        await client().signOut({ scope: 'local' });
        throw new IdentityError('configuration');
      }
    },
    async recover(email) {
      const response = await client().resetPasswordForEmail(institutionalEmail(email), { redirectTo: callbackUrl('recovery') });
      if (response.error?.code !== 'user_not_found') resultOf(response);
    },
    async reset(password) {
      const session = resultOf(await client().getSession()).session;
      if (!isRecovery(session)) throw new IdentityError('invalid_link');
      resultOf(await client().updateUser({ password }));
      await logout();
    },
    logout,
    listMfa: async (subject) => {
      const { all } = await forMfaSubject(subject, (mfa) => mfa.listFactors());
      return all.filter((factor) => factor.factor_type === 'totp');
    },
    enrollMfa: (subject) => forMfaSubject(subject, (mfa) => mfa.enroll({ factorType: 'totp' })),
    async cancelMfa(subject, factorId) {
      const { all } = await forMfaSubject(subject, (mfa) => mfa.listFactors());
      if (!all.some((factor) => factor.id === factorId && factor.factor_type === 'totp' && factor.status === 'unverified')) {
        throw new IdentityError('mfa_unavailable');
      }
      await forMfaSubject(subject, (mfa) => mfa.unenroll({ factorId }));
    },
    async verifyMfa(subject, code, factorId) {
      const { all } = await forMfaSubject(subject, (mfa) => mfa.listFactors());
      const factor = all.find((item) => item.factor_type === 'totp' &&
        (factorId ? item.id === factorId : item.status === 'verified'));
      if (!factor) throw new IdentityError('mfa_unavailable');
      await forMfaSubject(subject, (mfa) => mfa.challengeAndVerify({ factorId: factor.id, code }));
    },
  };
}

const settings = import.meta.env || {};
const url = settings.VITE_SUPABASE_URL;
const key = settings.VITE_SUPABASE_PUBLISHABLE_KEY;
const supabase = url && key?.startsWith('sb_publishable_') ? createClient(url, key, {
  auth: { storageKey: STORAGE_KEY, flowType: 'pkce', detectSessionInUrl: false, persistSession: true, autoRefreshToken: true },
}) : null;

export const authService = createAuthService(supabase?.auth, globalThis.window);
export const identityApi = createIdentityApi(supabase?.auth, (settings.VITE_IDENTITY_API_URL || '').replace(/\/$/, ''));
export const financeApi = createFinanceApi(supabase?.auth, (settings.VITE_IDENTITY_API_URL || '').replace(/\/$/, ''));
