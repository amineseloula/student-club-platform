import { useCallback, useState } from 'react';
import Button from '../../components/Button/Button';
import { usePages, useResource } from '../Identity/workspaceHooks';
import { CommunicationError, ResourceState, ShowMore } from './CommunicationPanel';
import { useCommsCopy } from './communicationCopy';
import { post, query, refreshNotificationCount, useComms, useCommsWrite } from './communicationState';
import styles from './Communications.module.css';

export function NotificationHistory() {
  const { language, t } = useCommsCopy();
  const { request, reload } = useComms();
  const write = useCommsWrite();
  const [unread, setUnread] = useState(false);
  const load = useCallback((cursor, signal) => request('/me/notifications' + query(cursor, {
    locale: language, unread_only: unread,
  }), { signal }), [request, unread, language]);
  const resource = usePages(load, reload);
  function mark(path, body) {
    return write.run(async () => {
      await request(path, post(body));
      resource.refresh();
      refreshNotificationCount();
    });
  }
  return <section className={styles.workspace}>
    <h1>{t('notifications')}</h1>
    <div className={styles.actions}>
      <Button href="#/membre/notifications/preferences" variant="secondary">{t('preferences')}</Button>
      <label className={styles.check}><input type="checkbox" checked={unread}
        onChange={(event) => setUnread(event.target.checked)} />{t('unread')}</label>
      <Button onClick={() => mark('/me/notifications/read-all')} disabled={write.busy || !resource.page?.unread_count}>{t('readAll')}</Button>
    </div>
    <CommunicationError error={write.error} />
    <ResourceState resource={resource} empty={!resource.page?.items.length} />
    <ul className={styles.records}>
      {resource.page?.items.map((item) => <li key={item.notification_id} className={styles.card}>
        <p dir={item.content.direction} lang={item.content.language}>{item.content.text}</p>
        <div className={styles.actions}>
          {item.reference.announcement_edition_id && <Button variant="secondary"
            href={`#/membre/annonces/${item.reference.announcement_edition_id}`}>{t('announcements')}</Button>}
          <Button variant="secondary" disabled={write.busy}
            onClick={() => mark(`/me/notifications/${item.notification_id}/reads`, { read: !item.read })}>
            {t(item.read ? 'unreadAction' : 'read')}
          </Button>
        </div>
      </li>)}
    </ul>
    <ShowMore resource={resource} />
  </section>;
}

export function NotificationPreferences() {
  const { t } = useCommsCopy();
  const { request, reload } = useComms();
  const load = useCallback((signal) => request('/me/notification-preferences', { signal }), [request]);
  const resource = useResource(load, reload);
  const write = useCommsWrite();
  return <section className={styles.workspace}>
    <h1>{t('preferences')}</h1>
    <Button href="#/membre/notifications" variant="secondary">{t('notifications')}</Button>
    <ResourceState resource={resource} empty={!resource.data?.length} />
    <CommunicationError error={write.error} retry={resource.refresh} />
    <div className={styles.card}>
      {resource.data?.map((item) => <label className={styles.check} key={`${item.template_edition_id}:${item.channel}`}>
        <input type="checkbox" checked={item.enabled} disabled={write.busy || item.essential} onChange={(event) => {
          const enabled = event.target.checked;
          void write.run(async () => {
            await request('/me/notification-preferences', { method: 'PUT', body: { preferences: [{
              template_edition_id: item.template_edition_id, channel: item.channel,
              expected_updated_at: item.updated_at, enabled,
            }] } });
            resource.refresh();
          });
        }} />
        <span>{t(item.purpose)} · {t(item.channel)} {item.essential && `(${t('essential')})`}</span>
      </label>)}
    </div>
  </section>;
}
