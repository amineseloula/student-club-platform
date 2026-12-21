import { useCallback } from 'react';
import Button from '../../../components/Button/Button';
import { completionCopy } from '../../Identity/completionCopy';
import { Card, Content } from '../../Identity/Workspace';
import { dateLabel, hasScope, scopes, useResource, useWorkspace } from '../../Identity/workspaceHooks';
import styles from '../../Identity/Workspace.module.css';

export default function BoardDashboard() {
  const { api, auth, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const canReadDirectory = hasScope(auth.account, scopes.directory);
  const canReview = hasScope(auth.account, scopes.membership);
  const canAudit = hasScope(auth.account, scopes.audit);
  const loadDirectory = useCallback((signal) => api.directory('?active_membership=true', signal), [api]);
  const loadReviewQueue = useCallback((signal) => api.reviewApplications('', signal), [api]);
  const loadJournal = useCallback((signal) => api.audit('?limit=5', signal), [api]);
  const directory = useResource(loadDirectory, auth.reload, canReadDirectory);
  const reviewQueue = useResource(loadReviewQueue, auth.reload, canReview);
  const journal = useResource(loadJournal, auth.reload, canAudit);
  const count = new Intl.NumberFormat(language);

  return <div className={styles.workspace} lang={language}>
    <h1>{labels.boardOverview}</h1>
    <div className={styles.grid}>
      <Card title={labels.directoryActive}>
        {canReadDirectory ? <Content resource={directory}>{(page) => <>
          <p><bdi>{count.format(page.items.length)}{page.next_after && '+'}</bdi></p>
          <Button href="#/bureau/membres" variant="secondary">{labels.directory}</Button>
        </>}</Content> : <p>{labels.sectionUnavailable}</p>}
      </Card>
      <Card title={labels.applicationsPending}>
        {canReview ? <Content resource={reviewQueue}>{(page) => <>
          <p><bdi>{count.format(page.items.length)}{page.next_id && '+'}</bdi></p>
          <Button href="#/bureau/candidatures" variant="secondary">{copy.applications}</Button>
        </>}</Content> : <p>{labels.sectionUnavailable}</p>}
      </Card>
    </div>
    <Card title={labels.journal}>
      {canAudit ? <Content resource={journal}>{(page) => <>
        {page.items.length ? <ul className={styles.records}>{page.items.map((entry) => <li key={entry.id}>
          <bdi>{entry.action}</bdi>
          <time dateTime={entry.occurred_at}>{dateLabel(entry.occurred_at, language)}</time>
        </li>)}</ul> : <p>{copy.none}</p>}
        <Button href="#/bureau/activite" variant="secondary">{copy.open}</Button>
      </>}</Content> : <p>{labels.sectionUnavailable}</p>}
    </Card>
  </div>;
}
