import { useCallback, useState } from 'react';
import Button from '../../components/Button/Button';
import { Field, Select } from '../../components/Form/Form';
import { completionCopy } from './completionCopy';
import { Card, CommandFeedback, Confirmation, Content, ReasonInput, ReferenceInput, Results, Workspace } from './Workspace';
import { dateLabel, hasScope, scopes, useConfirmation, useMutation, usePages, useResource, useWorkspace, uuidPattern } from './workspaceHooks';
import styles from './Workspace.module.css';

export function AccountPage() {
  const { api, auth, copy, language } = useWorkspace();
  const requests = usePages(api.ownPrivacy, auth.reload);
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  const pending = requests.page?.items.some(({ status }) => ['pending', 'policy_blocked'].includes(status));
  return <Workspace activePage="account" title={copy.privacy}>
    <Card title={copy.account}><p>{copy[auth.account.availability]}</p>
      <dl className={styles.facts}>
        <div><dt>{copy.student}</dt><dd>{auth.account.student_verified ? copy.verified : copy.unverified}</dd></div>
        <div><dt>{copy.member}</dt><dd>{auth.account.active_membership ? copy.memberActive : copy.memberInactive}</dd></div>
      </dl>
      <div className={styles.actions}>
        <Button href="#/membre/profil" variant="secondary">{copy.profile}</Button>
        <Button href="#/membre/authentification-forte" variant="secondary">{copy.mfa}</Button>
        <Button href="#/membre/securite" variant="secondary">{completionCopy(language).security}</Button>
        <Button disabled={mutation.busy} onClick={() => mutation.run('logout', {}, auth.logout)}>{copy.logout}</Button>
      </div>
    </Card>
    <Card title={copy.deleteRequest}>
      <p>{copy.deletionExplanation}</p>
      {requests.page && !pending && <div><Button variant="danger" disabled={mutation.busy} onClick={(event) => confirmation.confirm(
        copy.deleteRequest, () => mutation.run('privacy.submit', { scope: 'account' }, api.submitPrivacy, requests.refresh),
        copy.deletionExplanation, event.currentTarget,
      )}>{copy.deleteRequest}</Button></div>}
      <CommandFeedback mutation={mutation} />
    </Card>
    <Results title={copy.history} list={requests}>{(item) => <>
      <strong>{copy[item.status]}</strong><time dateTime={item.received_at}>{dateLabel(item.received_at, language)}</time>
      {item.status === 'pending' && <details><summary>{copy.withdrawRequest}</summary><form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const reason = new FormData(event.currentTarget).get('reason');
        confirmation.confirm(copy.withdrawRequest, () => mutation.run(`${item.id}/withdraw`, { reason },
          (body) => api.withdrawPrivacy(item.id, body), requests.refresh), undefined, event.nativeEvent.submitter);
      }}><ReasonInput id={`withdraw-${item.id}`} label={copy.reason} />
        <Button type="submit" disabled={mutation.busy}>{copy.withdrawRequest}</Button></form></details>}
    </>}</Results>
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}

export function PrivacyReviewPage() {
  const { api, auth, copy, language } = useWorkspace();
  const queue = usePages(api.privacyQueue, auth.reload);
  const [ref, choose] = useState('');
  const load = useCallback((signal) => api.privacyCase(ref, signal), [api, ref]);
  const request = useResource(load, auth.reload, Boolean(ref));
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  return <Workspace board activePage="privacy" title={copy.privacyQueue}>
    <Results title={copy.history} list={queue}>{(item) => <div className={styles.actions}>
      <strong>{copy[item.status]}</strong><time>{dateLabel(item.received_at, language)}</time>
      <Button variant="secondary" onClick={() => choose(item.id)}>{copy.caseDetails}</Button>
    </div>}</Results>
    {ref && <Card title={copy.caseDetails}><Content resource={request}>{(item) => <>
      <strong>{copy[item.status]}</strong><p>{dateLabel(item.received_at, language)}</p>
      {item.resolution_reason && <p>{item.resolution_reason}</p>}
      {hasScope(auth.account, scopes.accounts) && <div><Button variant="secondary" href={`#/bureau/comptes/${encodeURIComponent(item.account_id)}`}>{copy.lifecycle}</Button></div>}
      {item.status === 'pending' && <form className={styles.form} key={item.id} onSubmit={(event) => {
        event.preventDefault();
        const data = new FormData(event.currentTarget);
        const outcome = data.get('outcome');
        const body = { outcome, reason: data.get('reason') };
        confirmation.confirm(copy[outcome], () => mutation.run(`${item.id}/${outcome}`, body,
          (values) => api.decidePrivacy(item.id, values), () => { queue.refresh(); request.refresh(); }),
        copy.staffApprovalHint, event.nativeEvent.submitter);
      }}>
        <p>{copy.staffApprovalHint}</p>
        <Field label={copy.basis} htmlFor="privacy-outcome" required><Select id="privacy-outcome" name="outcome" required defaultValue=""
          options={[{ value: '', label: copy.select }, { value: 'approve', label: copy.approve }, { value: 'reject', label: copy.reject }]} /></Field>
        <ReasonInput id="privacy-reason" label={copy.reason} />
        <Button type="submit" disabled={mutation.busy}>{copy.confirmAction}</Button>
      </form>}
      <CommandFeedback mutation={mutation} />
    </>}</Content></Card>}
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}

export function LifecyclePage({ params }) {
  const { api, auth, copy, language } = useWorkspace();
  const [accountRef, setRef] = useState(() => new RegExp(`^${uuidPattern}$`).test(params?.id || '') ? params.id : '');
  const load = useCallback((signal) => api.lifecycle(accountRef, signal), [api, accountRef]);
  const loadHistory = useCallback((cursor, signal) => api.transitions(accountRef, cursor, signal), [api, accountRef]);
  const status = useResource(load, auth.reload, Boolean(accountRef));
  const history = usePages(loadHistory, auth.reload, Boolean(accountRef && status.data));
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  return <Workspace board activePage="accounts" title={copy.lifecycle}>
    <Card title={copy.account}>
      <form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const id = new FormData(event.currentTarget).get('reference');
        if (id === accountRef) { status.refresh(); history.refresh(); } else setRef(id);
      }}>
        <ReferenceInput id="account-reference" label={copy.accountRef} /><Button type="submit">{copy.open}</Button>
      </form>
      {accountRef && <Content resource={status}>{(account) => <>
        <p role="status"><strong>{copy[account.standing] || account.standing}</strong></p>
        {hasScope(auth.account, scopes.manageAccounts) && ['active', 'suspended'].includes(account.standing) && <form
          key={`${account.account_id}/${account.last_transition_id}`} className={styles.form} onSubmit={(event) => {
            event.preventDefault();
            const data = new FormData(event.currentTarget);
            const standing = data.get('standing');
            const title = standing === 'revoked' ? copy.revokeAccount : standing === 'active' ? copy.reactivate : copy.suspend;
            const values = { standing, reason: data.get('reason'), expected_transition_id: account.last_transition_id };
            confirmation.confirm(title, () => mutation.run(`${account.account_id}/${standing}`, values,
              (body) => api.transition(account.account_id, body), () => { status.refresh(); history.refresh(); }),
            standing === 'revoked' ? copy.revokeExplanation : undefined, event.nativeEvent.submitter);
          }}>
          <Field label={copy.account} htmlFor="transition-kind" required><Select id="transition-kind" name="standing" defaultValue="" required
            options={[{ value: '', label: copy.select }, account.standing === 'active'
              ? { value: 'suspended', label: copy.suspend } : { value: 'active', label: copy.reactivate },
            { value: 'revoked', label: copy.revokeAccount }]} /></Field>
          <ReasonInput id="transition-reason" label={copy.reason} />
          <Button type="submit" disabled={mutation.busy}>{copy.confirmAction}</Button>
        </form>}
      </>}</Content>}
      {mutation.error?.status === 409 && <Button variant="secondary" onClick={() => { status.refresh(); history.refresh(); }}>{copy.retry}</Button>}
      <CommandFeedback mutation={mutation} />
    </Card>
    {accountRef && status.data && <Results title={copy.transitions} list={history}>{(item) => <>
      <strong>{copy[item.previous_standing]} → {copy[item.new_standing]}</strong>
      <time>{dateLabel(item.decided_at, language)}</time><p>{item.reason}</p>
    </>}</Results>}
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}
