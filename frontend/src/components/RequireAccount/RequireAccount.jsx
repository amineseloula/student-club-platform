import { Fragment, useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { hasScope } from '../../pages/Identity/workspaceHooks';
import { completionCopy } from '../../pages/Identity/completionCopy';
import Button from '../Button/Button';
import Panel from '../Panel/Panel';
import styles from '../RequireBoardAuth/RequireBoardAuth.module.css';

export default function RequireAccount({ children, member = false, review = false, strong = false, capabilities }) {
  const auth = useAuth();
  const { t, message, language } = useIdentityCopy();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const canReview = auth.account?.permissions.some(({ permission, operation, scope }) =>
    permission === 'identity.verification.review' && operation === 'review' && scope === 'student_verification');
  const canAccess = !capabilities || capabilities.some((capability) => hasScope(auth.account, capability));
  const needsMfa = auth.phase === 'active' && (
    (review && auth.account?.review_mfa_required) || ((strong || (capabilities && !canAccess)) && auth.assurance !== 'aal2')
  );

  if (auth.phase === 'active' && (!member || auth.account.active_membership) && (!review || canReview)
    && canAccess && (!strong || auth.assurance === 'aal2')) {
    return <Fragment key={`${auth.subject}:${auth.user.id}`}>{children}</Fragment>;
  }
  if (auth.phase === 'loading') return <p role="status">{t.busy}</p>;

  async function run(action) {
    setError('');
    setBusy(true);
    try { await action(); } catch (failure) { setError(failure.code || 'auth_failed'); }
    finally { setBusy(false); }
  }

  return <div className={styles.guardShell}><Panel><div className={styles.guardCard}>
    <h1 className={styles.title}>{needsMfa ? t.mfa : t.access}</h1>
    {auth.phase === 'blocked' && <p role="alert">{message(auth.error || auth.account?.availability || 'forbidden')}</p>}
    {auth.error && auth.phase === 'signedOut' && <p role="alert">{message(auth.error)}</p>}
    {error && <p role="alert">{message(error)}</p>}
    {needsMfa && <form onSubmit={(event) => {
      event.preventDefault();
      const code = new FormData(event.currentTarget).get('code');
      void run(() => auth.verifyMfa(code));
    }}>
      <label>{t.mfaCode} <input name="code" required inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" dir="ltr" /></label>
      <Button type="submit" disabled={busy}>{t.mfa}</Button>
    </form>}
    <div className={styles.actions}>
      {needsMfa && <Button variant="secondary" href="#/membre/securite">{completionCopy(language).security}</Button>}
      {auth.phase === 'signedOut' && <Button href="#/connexion">{t.login}</Button>}
      {auth.phase === 'enrollment' && <Button href="#/inscription/identifiant">{t.enroll}</Button>}
      {auth.phase === 'recovery' && <Button href="#/reinitialiser-mot-de-passe">{t.reset}</Button>}
      {auth.phase === 'blocked' && <Button onClick={() => run(auth.reload)} disabled={busy}>{t.retry}</Button>}
      {auth.phase === 'active' && <Button href="#/membre/profil">{t.profile}</Button>}
      {auth.phase === 'active' && member && !auth.account.active_membership && <Button href="#/membre/adhesion">{t.member}</Button>}
      {['active', 'blocked', 'recovery', 'enrollment'].includes(auth.phase) && <Button variant="secondary"
        onClick={() => run(auth.logout)} disabled={busy}>{t.logout}</Button>}
      <Button href="#/" variant="secondary">{t.home}</Button>
    </div>
  </div></Panel></div>;
}
