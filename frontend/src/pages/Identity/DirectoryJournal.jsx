import { useCallback, useId, useState } from 'react';
import Button from '../../components/Button/Button';
import { Field, Select, TextInput } from '../../components/Form/Form';
import { nextCursor } from '../../services/identityApi';
import { completionCopy } from './completionCopy';
import { Card, Content, Results, Workspace } from './Workspace';
import { afterCursor, dateLabel, hasScope, scopes, timestamp, usePages, useWorkspace, uuidPattern } from './workspaceHooks';
import styles from './Workspace.module.css';

function parameters(filters, cursor = '') {
  const query = new URLSearchParams(cursor);
  for (const [key, value] of Object.entries(filters)) {
    if (value) query.set(key, value);
  }
  return query.size ? `?${query}` : '';
}

export function Directory({ purpose, onSelect }) {
  const { api, auth, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const prefix = useId();
  const [filters, setFilters] = useState({});
  const load = useCallback((cursor, signal) =>
    api.directory(parameters({ purpose, ...filters }, cursor), signal), [api, purpose, filters]);
  const list = usePages(load, auth.reload, true, afterCursor);
  const accountSearch = purpose === 'accounts';
  return <>
    <form className={styles.form} onSubmit={(event) => {
      event.preventDefault();
      const form = new FormData(event.currentTarget);
      setFilters({ search: form.get('search').trim(), active_membership: form.get('membership'), standing: form.get('standing') });
    }}>
      <Field label={accountSearch ? labels.accountSearch : labels.search} htmlFor={`${prefix}-search`}>
        <TextInput id={`${prefix}-search`} name="search" minLength={2} maxLength={120} autoComplete="off" />
      </Field>
      <div className={styles.grid}>
        <Field label={labels.membership} htmlFor={`${prefix}-membership`}><Select id={`${prefix}-membership`} name="membership"
          options={[{ value: '', label: labels.any }, { value: 'true', label: copy.memberActive },
            { value: 'false', label: copy.memberInactive }]} /></Field>
        {accountSearch && <Field label={copy.account} htmlFor={`${prefix}-standing`}><Select id={`${prefix}-standing`} name="standing"
          options={[{ value: '', label: labels.any }, ...['active', 'suspended', 'revoked'].map((value) =>
            ({ value, label: copy[value] }))]} /></Field>}
      </div>
      <Button type="submit">{labels.filter}</Button>
    </form>
    <Results title={accountSearch ? labels.accounts : labels.directory} list={list}>{(item) => <>
      <strong><bdi>{item.display_name || item.permanent_number || item.id}</bdi></strong>
      {item.display_name && item.permanent_number && <bdi>{item.permanent_number}</bdi>}
      <p>{item.active_membership ? copy.memberActive : copy.memberInactive} · {copy[item.standing] || labels.restricted}</p>
      {onSelect && <Button variant="secondary" onClick={() => onSelect(item)}>{labels.choose}</Button>}
      {accountSearch && item.account_id && <Button href={`#/bureau/comptes/${item.account_id}`} variant="secondary">{labels.chooseAccount}</Button>}
    </>}</Results>
  </>;
}

export function DirectoryPage() {
  const { auth, language } = useWorkspace();
  const labels = completionCopy(language);
  const accounts = hasScope(auth.account, scopes.accounts);
  const members = hasScope(auth.account, scopes.directory);
  return <Workspace board activePage="accounts" title={members ? labels.directory : labels.accounts}>
    {members && <Directory purpose="members" />}
    {accounts && (members ? <details><summary>{labels.accounts}</summary><Directory purpose="accounts" /></details>
      : <Directory purpose="accounts" />)}
  </Workspace>;
}

function saveAudit(page) {
  const url = URL.createObjectURL(new Blob([JSON.stringify(page, null, 2)], { type: 'application/json' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = 'governance-audit.json';
  link.click();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function AuditPage() {
  const { api, auth, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const [filters, setFilters] = useState({});
  const [actor, setActor] = useState('');
  const [exportResult, setExportResult] = useState({});
  const load = useCallback((cursor, signal) => api.audit(parameters(filters, cursor), signal), [api, filters]);
  const entries = usePages(load, auth.reload);
  const exportPage = async (cursor = '') => {
    setExportResult({ busy: true });
    try {
      const page = await api.exportAudit(parameters(filters, cursor));
      saveAudit(page);
      setExportResult({ cursor: nextCursor(page) });
    } catch (error) {
      setExportResult({ error });
      if ([401, 403].includes(error.status)) void auth.reload();
    }
  };
  return <Workspace board activePage="activity" title={labels.journal}>
    <Card title={labels.filter}>
      <form className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const form = Object.fromEntries(new FormData(event.currentTarget));
        setFilters({ ...form, from_at: timestamp(form.from_at), until_at: timestamp(form.until_at) });
        setExportResult({});
      }}>
        <div className={styles.grid}>
          <Field label={labels.actor} htmlFor="audit-actor"><TextInput id="audit-actor" name="actor_id" dir="ltr"
            value={actor} onChange={(event) => setActor(event.target.value)} maxLength={36} pattern={uuidPattern} /></Field>
          <Field label={labels.operation} htmlFor="audit-action"><TextInput id="audit-action" name="action" dir="ltr" maxLength={100} pattern="[a-z0-9._]+" /></Field>
          <Field label={labels.resource} htmlFor="audit-resource"><TextInput id="audit-resource" name="resource" dir="ltr" maxLength={60} pattern="[a-z_]+" /></Field>
          <Field label={copy.from} htmlFor="audit-from"><TextInput id="audit-from" name="from_at" type="datetime-local" /></Field>
          <Field label={labels.exclusive} htmlFor="audit-until"><TextInput id="audit-until" name="until_at" type="datetime-local" /></Field>
        </div>
        <p>{copy.localTime}</p>
        <Button type="submit" disabled={exportResult.busy}>{labels.filter}</Button>
      </form>
      <p>{labels.exportBound}</p>
      <Button variant="secondary" disabled={exportResult.busy} onClick={() => exportPage()}>{labels.export}</Button>
      {exportResult.cursor && <Button variant="secondary" onClick={() => exportPage(exportResult.cursor)}>{labels.continuation}</Button>}
      <Content resource={{ ...exportResult, refresh: () => exportPage() }}>{() => null}</Content>
    </Card>
    <Results title={labels.journal} list={entries}>{(item) => <>
      <strong><bdi>{item.action}</bdi></strong>
      <p>{dateLabel(item.occurred_at, language)} · <bdi>{item.result}</bdi></p>
      {item.resource && <p>{labels.resource} · <bdi>{item.resource} {item.resource_id}</bdi></p>}
      {item.reason && <p>{copy.reason} · <bdi>{item.reason}</bdi></p>}
      {item.actor_id && <><p>{labels.actor} · <bdi>{item.actor_id}</bdi></p>
        <Button variant="ghost" disabled={exportResult.busy} onClick={() => {
          setActor(item.actor_id);
          setFilters({ ...filters, actor_id: item.actor_id });
          setExportResult({});
        }}>{labels.useActor}</Button></>}
    </>}</Results>
  </Workspace>;
}
