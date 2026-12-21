import { useEffect, useState } from 'react';
import Button from '../../components/Button/Button';
import { Field, TextInput } from '../../components/Form/Form';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { completionCopy } from './completionCopy';
import { Card, Confirmation, Workspace } from './Workspace';
import { useConfirmation, useWorkspace } from './workspaceHooks';
import styles from './Workspace.module.css';

export function SecurityPage() {
  const { auth, copy, language } = useWorkspace();
  const { message } = useIdentityCopy();
  const labels = completionCopy(language);
  const [factors, setFactors] = useState(null);
  const [draft, setDraft] = useState(null);
  const [challenge, setChallenge] = useState(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const confirmation = useConfirmation();
  const { listMfa } = auth;
  useEffect(() => {
    let current = true;
    void listMfa().then((items) => { if (current) setFactors(items); },
      (failure) => { if (current) setError(failure.code || 'unavailable'); });
    return () => { current = false; };
  }, [listMfa]);

  const run = async (action) => {
    if (busy) return;
    setBusy(true);
    setError('');
    try { await action(); }
    catch (failure) { setError(failure.code || 'unavailable'); }
    finally { setBusy(false); }
  };
  const refresh = async () => setFactors(await listMfa());
  const discard = (id, trigger) => confirmation.confirm(labels.cancelFactor, () => run(async () => {
    await auth.cancelMfa(id);
    if (draft?.id === id) setDraft(null);
    await refresh();
  }), undefined, trigger);
  const incomplete = factors?.some(({ status }) => status === 'unverified');
  const providerImage = draft?.totp?.qr_code;
  return <Workspace title={labels.security} activePage="settings">
    <Card title={labels.factors}>
      {error && <p role="alert">{message(error)} <Button variant="ghost" onClick={() => run(refresh)} disabled={busy}>{copy.retry}</Button></p>}
      {factors === null && !error && <p role="status">{copy.busy}</p>}
      {factors?.length === 0 && <p>{copy.none}</p>}
      <ul className={styles.records}>{factors?.filter(({ id }) => id !== draft?.id).map((factor) =>
        <li key={factor.id}>
          {factor.friendly_name && <bdi>{factor.friendly_name}</bdi>}
          <span>{factor.status === 'verified' ? labels.verifiedFactor : labels.unverifiedFactor}</span>
          {factor.status === 'unverified' && <Button variant="secondary" disabled={busy}
            onClick={(event) => discard(factor.id, event.currentTarget)}>{labels.cancelFactor}</Button>}
          {factor.status === 'verified' && auth.assurance !== 'aal2' && !draft &&
            <Button variant="secondary" disabled={busy} onClick={() => setChallenge(factor.id)}>{copy.mfa}</Button>}
        </li>)}</ul>
      {incomplete && !draft && <p>{labels.retryEnroll}</p>}
      {factors && !draft && !incomplete && <Button disabled={busy} onClick={() => run(async () => {
        const factor = await auth.enrollMfa();
        setDraft(factor);
      })}>{labels.addFactor}</Button>}
      {draft && <form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const form = event.currentTarget;
        const code = new FormData(form).get('code');
        form.reset();
        void run(async () => {
          await auth.verifyMfa(code, draft.id);
          setDraft(null);
          await refresh();
        });
      }}>
        <p>{labels.scan}</p>
        {providerImage?.startsWith('data:image/svg+xml;utf-8,') &&
          <img className={styles.authenticatorQr} width="180" height="180" src={providerImage} alt={labels.scan} />}
        <details><summary>{labels.setupKey}</summary><p><bdi>{draft.totp.secret}</bdi></p></details>
        <Field label={copy.mfaCode} htmlFor="setup-code" required><TextInput id="setup-code" name="code"
          inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} dir="ltr" required /></Field>
        <div className={styles.actions}>
          <Button type="submit" disabled={busy}>{labels.verifyFactor}</Button>
          <Button variant="secondary" disabled={busy} onClick={(event) => discard(draft.id, event.currentTarget)}>{labels.cancelFactor}</Button>
        </div>
      </form>}
      {challenge && !draft && auth.assurance !== 'aal2' && <form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const form = event.currentTarget;
        const code = new FormData(form).get('code');
        form.reset();
        void run(async () => {
          await auth.verifyMfa(code, challenge);
          setChallenge(null);
        });
      }}>
        <Field label={copy.mfaCode} htmlFor="factor-code" required><TextInput id="factor-code" name="code"
          inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} dir="ltr" required /></Field>
        <div className={styles.actions}>
          <Button type="submit" disabled={busy}>{copy.mfa}</Button>
          <Button variant="secondary" onClick={() => setChallenge(null)} disabled={busy}>{copy.cancel}</Button>
        </div>
      </form>}
      <p>{labels.factorPolicy}</p>
    </Card>
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}
