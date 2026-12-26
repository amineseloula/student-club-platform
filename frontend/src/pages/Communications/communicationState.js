import { useCallback, useEffect, useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useResource } from '../Identity/workspaceHooks';

export const commsScopes = {
  edit: ['communications.edit', 'edit', 'announcement'],
  publish: ['communications.publish', 'publish', 'announcement'],
  readInbox: ['inbox.read', 'read', 'contact_conversation'],
  reply: ['inbox.reply', 'reply', 'contact_conversation'],
};

export function useComms(publicRequest = false) {
  const { api, reload, phase } = useAuth();
  const request = useCallback((path, options = {}) => api.communications(path, {
    ...options, public: publicRequest,
  }), [api, publicRequest]);
  return { request, reload: publicRequest ? undefined : reload, phase };
}

export function useCommsWrite() {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const run = async (action) => {
    setError(null);
    setBusy(true);
    try {
      return await action();
    } catch (failure) {
      setError(failure);
      return undefined;
    } finally {
      setBusy(false);
    }
  };
  return { run, busy, error };
}

export function query(cursor = '', params = {}) {
  const search = new URLSearchParams(cursor);
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== '') search.set(key, value);
  }
  return search.size ? `?${search}` : '';
}

export const newKey = () => crypto.randomUUID();
export const post = (body) => ({ method: 'POST', body });
export const patch = (body) => ({ method: 'PATCH', body });

const noticeChange = 'ldc-notices-changed';

export function refreshNotificationCount() {
  window.dispatchEvent(new Event(noticeChange));
}

export function useNotificationCount() {
  const { request, reload, phase } = useComms();
  const load = useCallback((signal) => request('/me/notifications?limit=1', { signal }), [request]);
  const { data, refresh } = useResource(load, reload, phase === 'active');
  useEffect(() => {
    if (phase !== 'active') return undefined;
    const interval = window.setInterval(refresh, 30000);
    window.addEventListener(noticeChange, refresh);
    return () => {
      window.clearInterval(interval);
      window.removeEventListener(noticeChange, refresh);
    };
  }, [phase, refresh]);
  return data?.unread_count ?? null;
}
