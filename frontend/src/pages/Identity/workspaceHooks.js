import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { nextCursor } from '../../services/identityApi';
import { workspaceCopy } from './workspaceCopy';

export { dateLabel, timestamp } from './clubCalendar';
export const afterCursor = (page) => page.next_after ? `?${new URLSearchParams({ after: page.next_after })}` : '';

export function useWorkspace() {
  const auth = useAuth();
  const { language, t, message } = useIdentityCopy();
  const copy = useMemo(() => ({ ...t, ...workspaceCopy(language) }), [language, t]);
  const api = useMemo(() => auth.api.packageA(auth.subject), [auth.api, auth.subject]);
  const explain = (failure) => {
    const code = failure.code || 'unavailable';
    if (failure.status === 401) return message('unauthenticated');
    if (failure.status === 403 || code === 'forbidden') return copy.noAccess;
    if (failure.status === 404) return copy.noRecord;
    if (['membership_pending', 'privacy_pending'].includes(code)) return copy.existingRequest;
    if (code === 'intake_closed') return copy.intakeClosed;
    if (code === 'term_exists') return copy.termExists;
    if (code === 'calendar_in_use') return copy.calendarInUse;
    if (code === 'membership_terms_required') return copy.acceptUpdatedTerms;
    if (failure.status === 409) return copy.stale;
    if (failure.status === 422) return copy.required;
    return copy.genericError;
  };
  return { auth, api, copy, language, explain };
}

export function hasScope(account, [permission, operation, scope]) {
  return Boolean(account?.permissions?.some((entry) => entry.permission === permission && entry.operation === operation && entry.scope === scope));
}

export const scopes = {
  membership: ['membership.review', 'review', 'membership'],
  calendar: ['configuration.manage', 'manage', 'membership_calendar'],
  clubSettings: ['configuration.club.manage', 'manage', 'club_identity'],
  roles: ['roles.manage', 'manage', 'governance_roles'],
  succession: ['succession.manage', 'manage', 'presidential_succession'],
  audit: ['audit.read', 'read', 'governance_history'],
  accounts: ['account.lifecycle.read', 'read', 'account_lifecycle'],
  directory: ['membership.directory.read', 'read', 'membership_directory'],
  manageAccounts: ['account.lifecycle.manage', 'manage', 'account_lifecycle'],
  privacy: ['privacy.account.review', 'review', 'account_deletion'],
};

export function useResource(load, reload, enabled = true) {
  const [generation, setGeneration] = useState(0);
  const [state, setState] = useState(null);
  const refresh = useCallback(() => setGeneration((value) => value + 1), []);
  useEffect(() => {
    if (!enabled) return undefined;
    const controller = new AbortController();
    Promise.resolve().then(() => controller.signal.aborted ? undefined : load(controller.signal)).then((data) => {
      if (!controller.signal.aborted) setState({ load, generation, data });
    }, (error) => {
      if (!controller.signal.aborted) {
        setState({ load, generation, error });
        if ([401, 403].includes(error.status)) void reload?.();
      }
    });
    return () => controller.abort();
  }, [enabled, load, generation, reload]);
  const current = enabled && state?.load === load && state.generation === generation ? state : null;
  return { data: current?.data, error: current?.error, busy: enabled && !current, refresh };
}

export function usePages(load, reload, enabled = true, cursorFor = nextCursor) {
  const first = useCallback((signal) => load('', signal), [load]);
  const initial = useResource(first, reload, enabled);
  const [continuation, setContinuation] = useState(null);
  const [busy, setBusy] = useState(false);
  const inFlight = useRef(false);
  const current = continuation?.first === initial.data ? continuation : null;
  const page = current?.page ?? initial.data;
  const cursor = page ? cursorFor(page) : '';
  const more = async () => {
    if (!cursor || inFlight.current) return;
    inFlight.current = true;
    setBusy(true);
    try {
      const next = await load(cursor);
      setContinuation({ first: initial.data, page: { ...next, items: [...page.items, ...next.items] } });
    } catch (error) {
      setContinuation({ first: initial.data, page, error });
      if ([401, 403].includes(error.status)) void reload?.();
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  };
  return { ...initial, page, error: current?.error || initial.error, cursor, more, loadingMore: busy };
}

export function useMutation(reload) {
  const receipts = useRef(new Map());
  const pending = useRef(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const [saved, setSaved] = useState(false);
  const run = async (name, body, send, savedHandler) => {
    if (pending.current) return;
    const fingerprint = JSON.stringify([name, body]);
    if (!receipts.current.has(fingerprint)) receipts.current.set(fingerprint, crypto.randomUUID());
    pending.current = true;
    setBusy(true);
    setError(null);
    setSaved(false);
    try {
      const result = await send({ ...body, idempotency_key: receipts.current.get(fingerprint) });
      receipts.current.delete(fingerprint);
      setSaved(true);
      await savedHandler?.(result);
    } catch (failure) {
      setError(failure);
      if ([401, 403].includes(failure.status)) void reload?.();
    } finally {
      pending.current = false;
      setBusy(false);
    }
  };
  return { busy, error, saved, run };
}

export function useConfirmation() {
  const [action, setAction] = useState(null);
  return { action, confirm: (title, run, description, trigger = document.activeElement) =>
    setAction({ title, run, description, trigger }), close: () => setAction(null) };
}

export const uuidPattern = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
