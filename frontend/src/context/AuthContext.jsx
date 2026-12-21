import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { authService, identityApi } from '../services/authService';
import { IdentityError } from '../services/identityApi';
import { AuthContext } from './useAuth';

const signedOut = { phase: 'signedOut', account: null, user: null, subject: null, assurance: null, error: null };

export function AuthProvider({ children, service = authService, api = identityApi }) {
  const [state, setState] = useState({ ...signedOut, phase: 'loading' });
  const [callback, setCallback] = useState(null);
  const generation = useRef(0);

  const resolveSession = useCallback(async (session, bind = false) => {
    const turn = ++generation.current;
    const apply = (value) => {
      if (turn === generation.current) setState(value);
    };
    if (!session) {
      apply(signedOut);
      return signedOut;
    }
    if (service.isRecovery(session)) {
      const recovery = { ...signedOut, phase: 'recovery' };
      apply(recovery);
      return recovery;
    }
    try {
      const subject = session.user.id;
      setState((current) => current.subject && current.subject !== subject
        ? { ...signedOut, phase: 'loading' } : current);
      const account = await (bind ? api.onboard(subject) : api.account(subject));
      // A confirmation delivered while the application was closed can leave a verified but unbound session.
      const current = account.availability === 'unbound' && !bind ? await api.onboard(subject) : account;
      const active = current.availability === 'active';
      const assurance = active && service.assurance ? await service.assurance().catch(() => null) : null;
      const value = {
        account: current,
        phase: active ? 'active' : 'blocked',
        user: active ? { id: current.person_id, name: session.user.email, email: session.user.email } : null,
        subject: active ? subject : null,
        assurance,
        error: null,
      };
      apply(value);
      return value;
    } catch (error) {
      if (error.status === 401 && turn === generation.current) {
        apply({ ...signedOut, error: 'unauthenticated' });
      } else {
        apply({ ...signedOut, phase: 'blocked', error: error.code || 'unavailable' });
      }
      if (bind) throw error;
      return signedOut;
    }
  }, [api, service]);

  const reload = useCallback(async () => {
    try {
      return await resolveSession(await service.session());
    } catch (error) {
      setState(error.code === 'configuration' ? signedOut : { ...signedOut, error: error.code });
      return signedOut;
    }
  }, [resolveSession, service]);

  useEffect(() => {
    let active = true;
    let started = false;
    let updateTimer;
    const unsubscribe = service.subscribe((event, session) => {
      if (!started || event === 'INITIAL_SESSION') return;
      window.clearTimeout(updateTimer);
      // Supabase holds its session lock while notifying listeners.
      updateTimer = window.setTimeout(() => {
        if (!active) return;
        if (event === 'PASSWORD_RECOVERY' && session) service.markRecovery(session);
        void resolveSession(session);
      }, 0);
    });
    void service.initialize().then(async (result) => {
      if (!active) return;
      setCallback(result ? { kind: result.kind, error: result.error } : null);
      started = true;
      if (result?.session) await resolveSession(result.session);
      else await reload();
    });
    return () => {
      active = false;
      generation.current += 1;
      window.clearTimeout(updateTimer);
      unsubscribe();
    };
  }, [reload, resolveSession, service]);

  const login = async (email, password) => {
    const result = await resolveSession(await service.login(email, password), true);
    if (result.phase !== 'active') throw new IdentityError(result.account?.availability || 'forbidden');
    return result.user;
  };

  const logout = async () => {
    await service.logout();
    await resolveSession(null);
  };

  const scopedApi = useMemo(() => state.subject && api.forSubject ? api.forSubject(state.subject) : api, [api, state.subject]);
  const listMfa = useCallback(() => service.listMfa(state.subject), [service, state.subject]);
  const value = {
    ...state,
    callback,
    api: scopedApi,
    isAuthenticated: state.phase === 'active',
    isBoardMember: Boolean(state.account?.management_available),
    login,
    signup: service.signup,
    recover: service.recover,
    reset: service.reset,
    logout,
    reload,
    listMfa,
    enrollMfa: () => service.enrollMfa(state.subject),
    cancelMfa: (factorId) => service.cancelMfa(state.subject, factorId),
    verifyMfa: async (code, factorId) => {
      await service.verifyMfa(state.subject, code, factorId);
      await reload();
    },
  };
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}
