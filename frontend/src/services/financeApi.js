// Finance API client (Work Package E). Read-only calls used by the board Budget page.
// Same request rules as identityApi.js: Supabase session token, one retry after a refreshed token,
// and errors turned into FinanceError(code, status) using the backend's { error: { code } } body.
// Money stays an exact DZD string here; pages convert it to a number only to display it.

export class FinanceError extends Error {
  constructor(code, status) {
    super(code);
    this.code = code;
    this.status = status;
  }
}

export function createFinanceApi(auth, baseUrl = '', fetcher = globalThis.fetch) {
  const request = async (path, signal) => {
    if (!auth) throw new FinanceError('configuration');
    const { data, error } = await auth.getSession();
    if (error) throw new FinanceError(error.status >= 500 || error.status === 0 ? 'unavailable' : 'unauthenticated');
    if (!data.session) throw new FinanceError('unauthenticated', 401);

    const send = async (token) => {
      try {
        return await fetcher(`${baseUrl}/api/v1${path}`, {
          signal,
          cache: 'no-store',
          headers: { Authorization: `Bearer ${token}` },
        });
      } catch (failure) {
        if (failure.name === 'AbortError') throw failure;
        throw new FinanceError('unavailable');
      }
    };

    const original = data.session.access_token;
    let response = await send(original);
    if (response.status === 401) {
      const refreshed = await auth.refreshSession();
      if (refreshed.data?.session && refreshed.data.session.user.id === data.session.user.id) {
        response = await send(refreshed.data.session.access_token);
      }
    }
    if (!response.ok) {
      const payload = await response.json().catch(() => null);
      throw new FinanceError(payload?.error?.code || 'unavailable', response.status);
    }
    return response.json();
  };

  const period = (from, to) => `?${new URLSearchParams({ from_date: from, to_date: to })}`;

  return {
    budgets: (signal) => request('/finance/budgets', signal),
    budget: (id, signal) => request(`/finance/budgets/${encodeURIComponent(id)}`, signal),
    ledgerTotals: (from, to, signal) => request(`/finance/ledger/totals${period(from, to)}`, signal),
  };
}
