import { useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { languages, useLocale } from '../../context/useLocale';
import styles from './LanguageSwitcher.module.css';

export default function LanguageSwitcher({ feedback = false }) {
  const { subject } = useAuth();
  return <LanguageButtons key={subject} feedback={feedback} />;
}

function LanguageButtons({ feedback }) {
  const { language, choose, loading, saving } = useLocale();
  const { t, message } = useIdentityCopy();
  const [notice, setNotice] = useState(null);

  async function select(code) {
    setNotice(null);
    try {
      if (await choose(code) && feedback) setNotice({ saved: true });
    } catch (error) {
      setNotice({ error: error.code || 'unavailable' });
    }
  }

  return <div className={styles.picker}>
    <div className={styles.options} role="group" aria-label={t.interfaceLanguage} dir="ltr">
      {Object.entries(languages).map(([code, name]) => (
        <button key={code} type="button" title={name} aria-pressed={language === code}
          disabled={loading || saving} onClick={() => void select(code)}>{code.toUpperCase()}</button>
      ))}
    </div>
    {notice?.error && <p className={feedback ? undefined : styles.error} role="alert">{message(notice.error)}</p>}
    {notice?.saved && <p role="status">{t.languageSaved}</p>}
  </div>;
}
