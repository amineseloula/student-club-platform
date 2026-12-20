import { useEffect, useRef } from 'react';
import BoardLayout from '../../components/BoardLayout/BoardLayout';
import MemberLayout from '../../components/MemberLayout/MemberLayout';
import Button from '../../components/Button/Button';
import { Field, TextArea, TextInput } from '../../components/Form/Form';
import { uuidPattern, useWorkspace } from './workspaceHooks';
import styles from './Workspace.module.css';

export function Workspace({ title, activePage, board = false, children }) {
  const { auth, copy, language } = useWorkspace();
  const content = <div className={styles.workspace} lang={language}>
    <h1>{title}</h1>
    {children}
  </div>;
  const statusCard = { title: copy.member, status: auth.account?.active_membership ? copy.memberActive : copy.memberInactive };
  return board ? <BoardLayout activePage={activePage} breadcrumbTitle={title} statusCard={statusCard}
    headerProps={{ roleBadge: copy.account, userRole: copy.account }}>{content}</BoardLayout>
    : <MemberLayout activePage={activePage} breadcrumbTitle={title} sidebarProps={{ statusCard }}
      headerProps={{ roleBadge: copy.account, userRole: copy.account }}>{content}</MemberLayout>;
}

export function Card({ title, children }) {
  return <section className={styles.card}><h2>{title}</h2>{children}</section>;
}

export function Content({ resource, children }) {
  const { copy, explain } = useWorkspace();
  if (resource.error) return <p role="alert">{explain(resource.error)} <Button variant="ghost" onClick={resource.refresh}>{copy.retry}</Button></p>;
  if (resource.busy) return <p role="status">{copy.busy}</p>;
  return resource.data ? children(resource.data) : null;
}

export function Results({ list, children, title, ariaLabel }) {
  const { copy, explain } = useWorkspace();
  return <Card title={title}>
    {list.error && <p role="alert">{explain(list.error)} <Button variant="ghost" onClick={list.refresh}>{copy.retry}</Button></p>}
    {list.busy && <p role="status">{copy.busy}</p>}
    {!list.error && list.page?.items.length === 0 && <p>{copy.none}</p>}
    <ul aria-label={ariaLabel} className={styles.records}>
      {list.page?.items.map((item) => <li key={item.id}>{children(item)}</li>)}
    </ul>
    {list.cursor && <Button variant="secondary" disabled={list.loadingMore} onClick={list.more}>{copy.next}</Button>}
  </Card>;
}

export function CommandFeedback({ mutation }) {
  const { copy, explain } = useWorkspace();
  return <>
    {mutation.error && <p className={styles.error} role="alert">{explain(mutation.error)}</p>}
    {mutation.saved && <p className={styles.success} role="status">{copy.success}</p>}
  </>;
}

export function ReferenceInput({ id, label, name = 'reference', defaultValue }) {
  return <Field label={label} htmlFor={id} required><TextInput id={id} name={name} defaultValue={defaultValue}
    required dir="ltr" pattern={uuidPattern} maxLength={36} autoComplete="off" /></Field>;
}

export function ReasonInput({ id, label, required = true, name = 'reason' }) {
  return <Field label={label} htmlFor={id} required={required}>
    <TextArea id={id} name={name} required={required} rows={3} maxLength={2000} />
  </Field>;
}

export function Confirmation({ confirmation }) {
  const { copy } = useWorkspace();
  const dialog = useRef(null);
  const action = confirmation.action;
  useEffect(() => {
    if (action && !dialog.current.open) dialog.current.showModal();
  }, [action]);
  if (!action) return null;
  return <dialog ref={dialog} className={styles.dialog} aria-label={action.title}
    onCancel={() => confirmation.close()} onClose={() => confirmation.close()}>
    <h2>{action.title}</h2>
    {action.description && <p>{action.description}</p>}
    <div className={styles.actions}>
      <Button variant="secondary" onClick={() => dialog.current.close()}>{copy.cancel}</Button>
      <Button variant="dark" onClick={() => { dialog.current.close(); void action.run(); }}>{copy.confirmAction}</Button>
    </div>
  </dialog>;
}
