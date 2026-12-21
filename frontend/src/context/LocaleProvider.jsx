import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { useAuth } from './useAuth';
import { languages, LocaleContext, PUBLIC_LANGUAGE_KEY } from './useLocale';

function publicLanguage() {
  try {
    const saved = localStorage.getItem(PUBLIC_LANGUAGE_KEY);
    if (Object.hasOwn(languages, saved)) return saved;
  } catch {
    // A restricted browser can still use the language selector for this visit.
  }
  return 'en';
}

export function LocaleProvider({ children }) {
  const { api, subject, phase } = useAuth();
  const [guest, setGuest] = useState(publicLanguage);
  const [profile, setProfile] = useState(null);
  const [savingApi, setSavingApi] = useState(null);
  const session = useRef(null);
  const active = phase === 'active' && Boolean(subject);

  useEffect(() => {
    if (!active) return undefined;
    const controller = new AbortController();
    session.current = { controller, api, saving: false };
    void api.profile(controller.signal).then((result) => {
      if (!controller.signal.aborted) {
        setProfile((current) => current?.api === api && current.revision >= result.revision
          ? current : { api, revision: result.revision, language: result.preferred_language_code });
      }
    }, () => {});
    return () => controller.abort();
  }, [active, api]);

  const preferred = active && profile?.api === api ? profile.language : null;
  const language = Object.hasOwn(languages, preferred) ? preferred : guest;
  useLayoutEffect(() => {
    document.documentElement.lang = language;
    document.documentElement.dir = language === 'ar' ? 'rtl' : 'ltr';
  }, [language]);

  async function choose(next) {
    if (!Object.hasOwn(languages, next) || phase === 'loading') return false;
    if (!active) {
      setGuest(next);
      try { localStorage.setItem(PUBLIC_LANGUAGE_KEY, next); } catch { /* Use the in-memory choice. */ }
      return true;
    }

    const current = session.current;
    if (current?.api !== api || current.controller.signal.aborted || current.saving) return false;
    current.saving = true;
    setSavingApi(api);
    try {
      const existing = await api.profile(current.controller.signal);
      if (current.controller.signal.aborted) return false;
      const result = existing.preferred_language_code === next ? existing : await api.updateProfile({
        expected_revision: existing.revision,
        preferred_language_code: next,
      });
      if (current.controller.signal.aborted) return false;
      setProfile({ api, revision: result.revision, language: result.preferred_language_code });
      return true;
    } finally {
      current.saving = false;
      setSavingApi((value) => value === api ? null : value);
    }
  }

  return <LocaleContext.Provider value={{ language, choose, loading: phase === 'loading',
    saving: active && savingApi === api }}>{children}</LocaleContext.Provider>;
}
