import { useCallback, useEffect, useRef, useState } from 'react';
import Button from '../../components/Button/Button';
import { Field, Select, TextInput } from '../../components/Form/Form';
import { completionCopy } from './completionCopy';
import { Directory } from './DirectoryJournal';
import RequireAccount from '../../components/RequireAccount/RequireAccount';
import { Card, CommandFeedback, Confirmation, Content, ReasonInput, ReferenceInput, Results, Workspace } from './Workspace';
import { dateLabel, hasScope, scopes, timestamp, useConfirmation, useMutation, usePages, useResource, useWorkspace } from './workspaceHooks';
import styles from './Workspace.module.css';

function DateField({ name, label, required }) {
  return <Field label={label} htmlFor={name} required={required}>
    <TextInput id={name} name={name} type="datetime-local" step="1" required={required} />
  </Field>;
}

function TargetSearch({ purpose, onSelect }) {
  const { language } = useWorkspace();
  const [open, setOpen] = useState(false);
  const trigger = useRef(null);
  return <details open={open} onToggle={(event) => setOpen(event.currentTarget.open)}>
    <summary ref={trigger}>{completionCopy(language).directory}</summary>
    {open && <Directory purpose={purpose} onSelect={(item) => {
      onSelect(item.id);
      setOpen(false);
      trigger.current.focus();
    }} />}
  </details>;
}

function RoleActions({ roles, refresh }) {
  const { api, auth, copy } = useWorkspace();
  const [target, setTarget] = useState('');
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  const delegable = roles.filter((role) => role.delegable);
  return <Card title={copy.grant}>
    {delegable.length === 0 ? <p>{copy.none}</p> : <><TargetSearch purpose="role" onSelect={setTarget} /><form className={styles.form} onSubmit={(event) => {
      event.preventDefault();
      const form = event.currentTarget;
      const fields = new FormData(form);
      const body = { person_id: fields.get('person'), role_id: fields.get('role'), reason: fields.get('reason'),
        starts_at: timestamp(fields.get('role-start')), ends_at: timestamp(fields.get('role-end')) };
      confirmation.confirm(copy.grant, () => mutation.run('grant', body, api.grantRole, () => { form.reset(); setTarget(''); refresh(); }),
        undefined, event.nativeEvent.submitter);
    }}>
      <ReferenceInput label={copy.subjectRef} id="role-person" name="person" value={target} onChange={(event) => setTarget(event.target.value)} />
      <Field label={copy.role} htmlFor="role-id" required><Select id="role-id" name="role" required defaultValue=""
        options={[{ value: '', label: copy.select }, ...delegable.map((role) => ({ value: role.id, label: role.title }))]} /></Field>
      <div className={styles.grid}><DateField name="role-start" label={copy.from} /><DateField name="role-end" label={copy.until} /></div>
      <p>{copy.localTime}</p>
      <ReasonInput id="grant-reason" label={copy.reason} />
      <Button type="submit" disabled={mutation.busy}>{copy.grant}</Button>
    </form></>}
    <CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} />
  </Card>;
}

function GrantItem({ grant, roles, revoke, refresh }) {
  const { api, auth, copy, language } = useWorkspace();
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  const role = roles.find(({ id }) => id === grant.role_id);
  return <>
    <strong>{role?.title || grant.role_id} · {copy[grant.status]}</strong>
    <p>{dateLabel(grant.starts_at, language)} – {dateLabel(grant.ends_at, language)}</p>
    {revoke && <details><summary>{copy.subjectRef}</summary><bdi>{grant.person_id}</bdi></details>}
    {grant.revocation_reason && <p>{grant.revocation_reason}</p>}
    {revoke && role?.delegable && ['within_dates', 'scheduled'].includes(grant.status) && grant.person_id !== auth.user.id &&
      <details><summary>{copy.revokeGrant}</summary><form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const body = { reason: new FormData(event.currentTarget).get('reason') };
        confirmation.confirm(copy.revokeGrant, () => mutation.run(grant.id, body,
          (values) => api.revokeRole(grant.id, values), refresh), undefined, event.nativeEvent.submitter);
      }}>
        <ReasonInput id={`revoke-${grant.id}`} label={copy.reason} />
        <Button variant="danger" type="submit" disabled={mutation.busy}>{copy.revokeGrant}</Button>
      </form></details>}
    <CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} />
  </>;
}

function Nomination({ onCreated }) {
  const { api, auth, copy } = useWorkspace();
  const [target, setTarget] = useState('');
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  return <Card title={copy.nominate}><TargetSearch purpose="nomination" onSelect={setTarget} /><form className={styles.form} onSubmit={(event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const fields = new FormData(form);
    const body = { nominee_person_id: fields.get('person'), reason: fields.get('reason'),
      starts_at: timestamp(fields.get('mandate-start')), ends_at: timestamp(fields.get('mandate-end')),
      offer_expires: timestamp(fields.get('offer-cutoff')) };
    confirmation.confirm(copy.nominate, () => mutation.run('succession.nominate', body, api.nomination, (created) => {
      form.reset(); setTarget(''); onCreated(created);
    }), undefined, event.nativeEvent.submitter);
  }}>
    <ReferenceInput id="nominee" label={copy.subjectRef} name="person" value={target} onChange={(event) => setTarget(event.target.value)} />
    <div className={styles.grid}>
      <DateField name="mandate-start" label={copy.from} required />
      <DateField name="mandate-end" label={copy.until} required />
      <DateField name="offer-cutoff" label={copy.expires} required />
    </div>
    <p>{copy.localTime}</p>
    <ReasonInput id="nomination-reason" label={copy.reason} />
    <Button type="submit" disabled={mutation.busy}>{copy.nominate}</Button>
  </form><CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} /></Card>;
}

function SuccessionDetails({ item, refresh }) {
  const { api, auth, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const [now, setNow] = useState(() => Date.now());
  const [copyStatus, setCopyStatus] = useState('');
  const [declining, setDeclining] = useState(false);
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, []);
  const nominee = item.nominee_person_id === auth.user.id;
  const open = Date.parse(item.starts_at) <= now && now < Date.parse(item.offer_expires);
  const canRespond = item.status === 'pending' && nominee && now < Date.parse(item.offer_expires);
  const accepted = item.status === 'accepted';
  const canInstall = !nominee && item.confirmed_at && (item.current_operator ?? hasScope(auth.account, scopes.succession));
  const dates = { starts_at: item.starts_at, ends_at: item.ends_at, offer_expires: item.offer_expires };
  const send = (title, action, body, trigger) => confirmation.confirm(title,
    () => mutation.run(`${item.id}/${title}`, body, (values) => action(item.id, values), refresh), undefined, trigger);
  return <Card title={copy.succession}>
    <p role="status"><strong>{copy[item.status] || item.status}</strong></p>
    <dl className={styles.facts}>
      <div><dt>{labels.position}</dt><dd>{labels.president}</dd></div>
      {item.outgoing_person_id && <div><dt>{labels.outgoing}</dt><dd><bdi>{item.outgoing_name || item.outgoing_person_id}</bdi></dd></div>}
      <div><dt>{labels.nominee}</dt><dd><bdi>{item.nominee_name || item.nominee_person_id}</bdi></dd></div>
      <div><dt>{copy.from}</dt><dd>{dateLabel(item.starts_at, language)}</dd></div>
      <div><dt>{copy.until}</dt><dd>{dateLabel(item.ends_at, language)}</dd></div>
      <div><dt>{copy.expires}</dt><dd>{dateLabel(item.offer_expires, language)}</dd></div>
    </dl>
    {!nominee && <details><summary>{copy.caseRef}</summary><bdi>{item.id}</bdi></details>}
    {!nominee && <div><Button variant="secondary" onClick={async () => {
      try {
        await navigator.clipboard.writeText(item.id);
        setCopyStatus(copy.copied);
      } catch { setCopyStatus(copy.genericError); }
    }}>{copy.copyReference}</Button>{copyStatus && <p role="status">{copyStatus}</p>}</div>}
    {accepted && now < Date.parse(item.starts_at) && <p>{copy.pendingHandover}</p>}
    <div className={styles.actions}>
      {canRespond && <><Button disabled={mutation.busy} onClick={(event) => send(copy.accept, api.respondSuccession,
        { ...dates, response: 'accept' }, event.currentTarget)}>{copy.accept}</Button>
        <Button variant="secondary" onClick={() => setDeclining(!declining)}>{copy.decline}</Button></>}
      {accepted && open && nominee && !item.confirmed_at && <Button disabled={mutation.busy}
        onClick={(event) => send(copy.confirmHandover, api.confirmSuccession, dates, event.currentTarget)}>{copy.confirmHandover}</Button>}
      {accepted && open && canInstall && <Button disabled={mutation.busy}
        onClick={(event) => send(copy.install, api.installSuccession, dates, event.currentTarget)}>{copy.install}</Button>}
      <Button variant="ghost" disabled={mutation.busy} onClick={() => mutation.run(`${item.id}/check`, {},
        (body) => api.checkSuccession(item.id, body), refresh)}>{copy.reviewStatus}</Button>
    </div>
    {declining && canRespond && <form className={styles.form} onSubmit={(event) => {
      event.preventDefault();
      send(copy.decline, api.respondSuccession, { response: 'decline', reason: new FormData(event.currentTarget).get('reason') },
        event.nativeEvent.submitter);
    }}><ReasonInput id="decline-reason" label={copy.reason} /><Button variant="danger" type="submit" disabled={mutation.busy}>{copy.decline}</Button></form>}
    <CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} />
  </Card>;
}

export function GovernancePage() {
  const { api, auth, copy, language } = useWorkspace();
  const roles = useResource(api.roles, auth.reload);
  const permissions = useResource(api.permissions, auth.reload);
  const canGrant = hasScope(auth.account, scopes.roles);
  const canAudit = hasScope(auth.account, scopes.audit);
  const canNominate = hasScope(auth.account, scopes.succession);
  const canReviewGrants = auth.assurance === 'aal2';
  const offers = usePages(api.successionOffers, auth.reload, canReviewGrants);
  const mine = usePages(api.ownGrants, auth.reload, canReviewGrants);
  const grants = usePages(api.grants, auth.reload, canAudit);
  const mandates = usePages(api.mandates, auth.reload, canAudit);
  const [reference, setReference] = useState('');
  const load = useCallback((signal) => api.succession(reference, signal), [api, reference]);
  const current = useResource(load, auth.reload, Boolean(reference && canReviewGrants));
  const refresh = async () => {
    const actor = await auth.reload();
    mine.refresh();
    current.refresh();
    offers.refresh();
    if (hasScope(actor.account, scopes.audit)) {
      grants.refresh();
      mandates.refresh();
    }
  };
  return <Workspace board={canGrant || canAudit || canNominate} activePage="governance" title={copy.governance}>
    <Card title={copy.roles}><Content resource={roles}>{(items) => items.length ? <ul className={styles.records}>
      {items.map((role) => <li key={role.id}><strong>{role.title}</strong>
        {role.permissions.length > 0 && <ul>{role.permissions.map((entry) =>
          <li key={`${entry.permission}/${entry.operation}/${entry.scope}`}><bdi>{entry.permission}</bdi></li>)}</ul>}</li>)}
    </ul> : <p>{copy.none}</p>}</Content></Card>
    <Card title={copy.permissions}><Content resource={permissions}>{(items) => items.length ? <ul className={styles.records}>
      {items.map((entry) => <li key={entry.permission}><strong>{entry.name}</strong><bdi>{entry.operation} · {entry.scope}</bdi></li>)}
    </ul> : <p>{copy.none}</p>}</Content></Card>
    {canGrant && roles.data && <RoleActions roles={roles.data} refresh={refresh} />}
    {canReviewGrants ? <Results title={copy.ownGrants} list={mine}>{(grant) => <GrantItem key={grant.id} grant={grant}
      roles={roles.data || []} revoke={false} refresh={refresh} />}</Results> : <Card title={copy.ownGrants}>
      <Button href="#/membre/authentification-forte">{copy.mfa}</Button></Card>}
    {canAudit && <><Results title={copy.grants} list={grants}>{(grant) => <GrantItem key={grant.id} grant={grant}
      roles={roles.data || []} revoke={canGrant} refresh={refresh} />}</Results>
    <Results title={copy.mandates} list={mandates}>{(item) => <><strong>{copy[item.status]}</strong>
      <span>{dateLabel(item.starts_at, language)} – {dateLabel(item.actual_end ?? item.ends_at, language)}</span>
      <details><summary>{copy.subjectRef}</summary><bdi>{item.person_id}</bdi></details></>}</Results></>}
    {canNominate && <Nomination onCreated={({ id }) => { setReference(id); offers.refresh(); }} />}
    {canReviewGrants && <Results title={completionCopy(language).inbox} list={offers}>{(item) => <>
      <strong>{copy[item.status] || item.status}</strong> · {dateLabel(item.starts_at, language)} – {dateLabel(item.ends_at, language)}
      <p><bdi>{item.nominee_name || item.nominee_person_id}</bdi></p>
      <Button variant="secondary" onClick={() => { if (reference === item.id) current.refresh(); else setReference(item.id); }}>
        {copy.open}
      </Button>
    </>}</Results>}
    <Card title={copy.succession}>
      {!canReviewGrants ? <Button href="#/membre/authentification-forte">{copy.mfa}</Button> : <form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const id = new FormData(event.currentTarget).get('reference');
        if (id === reference) current.refresh(); else setReference(id);
      }}>
        <ReferenceInput id="open-succession" label={copy.caseRef} /><Button type="submit">{copy.open}</Button>
      </form>}
    </Card>
    {reference && canReviewGrants && <Content resource={current}>{(item) =>
      <SuccessionDetails key={item.id} item={{ ...item, ...offers.page?.items.find((offer) => offer.id === item.id),
        status: item.status, confirmed_at: item.confirmed_at }} refresh={refresh} />}</Content>}
  </Workspace>;
}

export function StrongAuthenticationPage() {
  const { copy } = useWorkspace();
  return <RequireAccount strong><Workspace activePage="governance" title={copy.mfa}>
    <div className={styles.actions}><Button href="#/membre/gouvernance">{copy.governance}</Button>
      <Button variant="secondary" href="#/membre/compte">{copy.privacy}</Button>
      <Button variant="secondary" href="#/bureau/candidatures">{copy.applications}</Button>
    </div>
  </Workspace></RequireAccount>;
}
