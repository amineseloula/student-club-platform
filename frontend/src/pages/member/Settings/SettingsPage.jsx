import { useState } from 'react';
import Button from '../../../components/Button/Button';
import LanguageSwitcher from '../../../components/LanguageSwitcher/LanguageSwitcher';
import { useAuth } from '../../../context/useAuth';
import { useIdentityCopy } from '../../../context/useIdentityCopy';
import { Card, Workspace } from '../../Identity/Workspace';
import { completionCopy } from '../../Identity/completionCopy';

export default function SettingsPage() {
  const { logout } = useAuth();
  const { t, message, language } = useIdentityCopy();
  const [signingOut, setSigningOut] = useState(false);
  const [signOutError, setSignOutError] = useState('');

  async function signOut() {
    setSigningOut(true);
    setSignOutError('');
    try { await logout(); } catch (failure) { setSignOutError(failure.code || 'unavailable'); }
    finally { setSigningOut(false); }
  }

  return <Workspace activePage="settings" title={t.settings}>
    <Card title={t.interfaceLanguage}><LanguageSwitcher feedback /></Card>
    <Card title={t.account}>
      <Button href="#/membre/securite">{completionCopy(language).security}</Button>
      <Button variant="secondary" disabled={signingOut} onClick={signOut}>{t.logout}</Button>
      {signOutError && <p role="alert">{message(signOutError)}</p>}
    </Card>
  </Workspace>;
}
