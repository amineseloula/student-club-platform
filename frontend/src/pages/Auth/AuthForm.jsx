import { useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import styles from './AuthPage.module.css';

export default function AuthForm({ mode, onSignedIn, onNavigate }) {
  const { t, message } = useIdentityCopy();
  const auth = useAuth();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const resetAllowed = auth.phase === 'recovery' && !auth.callback?.error;

  async function submit(event) {
    event.preventDefault();
    const values = new FormData(event.currentTarget);
    const email = values.get('email');
    const password = values.get('password');
    setBusy(true);
    setError('');
    try {
      if (mode === 'login') onSignedIn?.(await auth.login(email, password));
      if (mode === 'signup') {
        await auth.signup(email, password);
        setSuccess(t.sent);
      }
      if (mode === 'forgot') {
        await auth.recover(email);
        setSuccess(t.recoverySent);
      }
      if (mode === 'reset') {
        await auth.reset(password);
        setSuccess(t.resetSaved);
      }
    } catch (error) {
      setError(error.code || 'auth_failed');
    } finally {
      setBusy(false);
    }
  }

  if (success) return <p className={styles.success} role="status">{success} <a href="#/connexion" onClick={onNavigate}>{t.login}</a></p>;
  if (mode === 'confirm') {
    const errorCode = auth.callback?.error || auth.error || (auth.phase === 'blocked' && auth.account?.availability);
    return <>
      {auth.phase === 'loading' ? <p role="status">{t.busy}</p> :
        <p role={errorCode ? 'alert' : 'status'}>{errorCode ? message(errorCode) : auth.isAuthenticated ? t.confirmed : t.sent}</p>}
      <a href={auth.isAuthenticated ? '#/membre/profil' : '#/connexion'}>{auth.isAuthenticated ? t.profile : t.login}</a>
    </>;
  }
  if (mode === 'reset' && !resetAllowed) {
    return auth.phase === 'loading' ? <p role="status">{t.busy}</p> : <>
      <p role="alert">{message(auth.callback?.error || 'invalid_link')}</p>
      <a href="#/mot-de-passe-oublie">{t.forgot}</a>
    </>;
  }

  return <form className={styles.form} onSubmit={submit}>
    {error && <p role="alert">{message(error)}</p>}
    {mode !== 'reset' && <label>{t.email}<input name="email" type="email" dir="ltr" autoComplete="username" required maxLength={73} /></label>}
    {mode !== 'forgot' && <label>{mode === 'reset' ? t.newPassword : t.password}
      <input name="password" type="password" required autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
        minLength={mode === 'login' ? undefined : 8} maxLength={72} />
    </label>}
    <button type="submit" disabled={busy}>{busy ? t.busy : t[mode]}</button>
    {mode === 'login' && <p className={styles.alt}><a href="#/mot-de-passe-oublie" onClick={onNavigate}>{t.forgotten}</a></p>}
  </form>;
}
