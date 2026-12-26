import { useCallback, useEffect, useRef, useState } from 'react';
import Button from '../../components/Button/Button';
import { useAuth } from '../../context/useAuth';
import { languages } from '../../context/useLocale';
import { hasScope, useMutation, usePages, useResource } from '../Identity/workspaceHooks';
import { CommunicationError, ResourceState, ShowMore } from './CommunicationPanel';
import { useCommsCopy } from './communicationCopy';
import { commsScopes, newKey, patch, post, query, useComms, useCommsWrite } from './communicationState';
import styles from './Communications.module.css';

const prefix = (publicOnly) => publicOnly ? '#/annonces' : '#/membre/annonces';
const audienceKinds = ['public', 'verified_student', 'active_member', 'role', 'event_participants'];
const split = (value) => [...new Set(value.split(',').map((item) => item.trim()).filter(Boolean))];
const displayDate = (value, language) => value ? new Intl.DateTimeFormat(language, {
  dateStyle: 'medium', timeStyle: 'short', timeZone: 'Africa/Algiers',
}).format(new Date(value)) : '';

export function PublicAnnouncements({ params }) {
  return <AnnouncementFeed params={params} publicOnly />;
}

export function AnnouncementFeed({ params, publicOnly = false }) {
  return params?.id
    ? <AnnouncementDetail id={params.id} publicOnly={publicOnly} />
    : <AnnouncementList publicOnly={publicOnly} />;
}

function AnnouncementList({ publicOnly }) {
  const { request, reload } = useComms(publicOnly);
  const { t, language } = useCommsCopy();
  const [unread, setUnread] = useState(false);
  const load = useCallback((cursor, signal) => request('/announcements' + query(cursor, {
    locale: language, unread_only: unread,
  }), { signal }), [request, language, unread]);
  const resource = usePages(load, reload);
  return <section className={styles.workspace}>
    <h1>{t('announcements')}</h1>
    {!publicOnly && <label className={styles.check}>
      <input type="checkbox" checked={unread} onChange={(event) => setUnread(event.target.checked)} />
      {t('unread')}
    </label>}
    <ResourceState resource={resource} empty={!resource.page?.items.length} />
    <ul className={styles.records}>
      {resource.page?.items.map((item) => <li key={item.edition_id} className={styles.card} dir={item.content?.direction}>
        <h2 lang={item.content?.language}>
          <a href={`${prefix(publicOnly)}/${item.edition_id}`}>{item.content?.subject}</a>
        </h2>
        <time dateTime={item.published_at}>{displayDate(item.published_at, language)}</time>
      </li>)}
    </ul>
    <ShowMore resource={resource} />
  </section>;
}

function AnnouncementDetail({ id, publicOnly }) {
  const { request, reload } = useComms(publicOnly);
  const { t, language } = useCommsCopy();
  const write = useCommsWrite();
  const path = `/announcements/${encodeURIComponent(id)}`;
  const load = useCallback((signal) => request(path + query('', { locale: language }), { signal }), [request, path, language]);
  const resource = useResource(load, reload);
  const item = resource.data;
  async function download(asset) {
    const filename = `announcement-${asset}`;
    const content = await request(`${path}/attachments/${asset}/content`, { blob: true });
    const url = URL.createObjectURL(content);
    const link = document.createElement('a');
    link.href = url;
    link.download = `${filename}.${content.type === 'application/pdf' ? 'pdf' : 'png'}`;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
  return <section className={styles.workspace}>
    <Button href={prefix(publicOnly)} variant="secondary">{t('back')}</Button>
    <ResourceState resource={resource} />
    <CommunicationError error={write.error} />
    {item && <article className={styles.card}>
      <div lang={item.content?.language} dir={item.content?.direction}>
        <h1>{item.content?.subject}</h1>
        <p className={styles.prose}>{item.content?.message}</p>
      </div>
      <div className={styles.actions}>
        {item.attachments.map((asset, index) => <Button key={asset} variant="secondary" disabled={write.busy}
          onClick={() => write.run(() => download(asset))}>{t('attachment')} {index + 1}</Button>)}
        {!publicOnly && <Button disabled={write.busy} onClick={() => write.run(async () => {
          await request(`${path}/reads`, post({ read: !item.read }));
          resource.refresh();
        })}>{t(item.read ? 'unreadAction' : 'read')}</Button>}
      </div>
    </article>}
  </section>;
}

export function AnnouncementManagement({ params, newDraft = false }) {
  const { request, reload } = useComms();
  const { t, language } = useCommsCopy();
  const { account } = useAuth();
  const edit = hasScope(account, commsScopes.edit);
  const publish = hasScope(account, commsScopes.publish);
  const id = params?.id;
  const savedRow = useRef(null);
  const listLoad = useCallback(async (cursor, signal) => {
    const rows = await request('/staff/announcements' + query(cursor, { locale: language, limit: 21 }), { signal });
    const items = rows.slice(0, 20);
    return { items, next: rows.length > 20 ? 'before_revision=' + items.at(-1).revision_number : '' };
  }, [request, language]);
  const editLoad = useCallback((signal) => request(`/staff/announcements/${encodeURIComponent(id)}`, { signal }), [request, id]);
  const list = usePages(listLoad, reload, !id && !newDraft, (page) => page.next);
  useEffect(() => { savedRow.current?.focus(); }, [params?.saved, list.data]);
  const detail = useResource(editLoad, reload, Boolean(id));
  const write = useMutation(reload);
  const [schedules, setSchedules] = useState({});
  const back = '#/bureau/annonces';

  function release(item, action, body) {
    return write.run(`${item.edition_id}:${action}`, body || {}, (payload) => request(
      `/announcements/${item.edition_id}/${action}`, post(body ? payload : {})
    ), list.refresh);
  }

  return <section className={styles.workspace}>
    <h1>{t('manage')}</h1>
    <CommunicationError error={write.error} />
    {(id || newDraft) ? <>
      <Button href={back} variant="secondary">{t('back')}</Button>
      <ResourceState resource={detail} />
      {edit && (newDraft || detail.data) && <AnnouncementEditor key={id || 'new'} initial={detail.data}
        onSave={(body) => write.run(id || 'new', body, (payload) => request(
          id ? `/announcements/${id}` : '/announcements',
          id ? patch(body) : post(payload)
        ), (saved) => { window.location.hash = back + '/edition/' + saved.edition_id; })}
        busy={write.busy} />}
    </> : <>
      {edit && <Button href="#/bureau/annonces/nouvelle">{t('newDraft')}</Button>}
      <ResourceState resource={list} empty={!list.page?.items.length} />
      <ul className={styles.records}>
        {list.page?.items.map((item) => {
          const editable = ['draft', 'scheduled'].includes(item.release_stage);
          return <li key={item.edition_id} className={styles.card} tabIndex={-1}
            ref={params?.saved === item.edition_id ? savedRow : undefined}>
            <h2>{item.editorial_title}</h2>
            <p>{t('revision')} {item.revision_number} · {item.content?.subject}</p>
            <p>{t(item.release_stage)} {displayDate(item.scheduled_for || item.published_at, language)}</p>
            <div className={styles.actions}>
              {edit && <Button href={`#/bureau/annonces/${item.edition_id}/modifier`} variant="secondary">{t('edit')}</Button>}
              {edit && <Button variant="secondary" onClick={() => release(item, 'copies')} disabled={write.busy}>{t('copy')}</Button>}
              {publish && item.release_stage === 'draft' && <Button
                onClick={() => release(item, 'releases', {})} disabled={write.busy}>{t('publish')}</Button>}
              {publish && ['draft', 'published'].includes(item.release_stage) && <Button variant="secondary"
                onClick={() => write.run('pin', {}, () => request(`/announcements/${item.edition_id}/pin`, post({ pinned: !item.pinned })), list.refresh)}
                disabled={write.busy}>{t(item.pinned ? 'unpin' : 'pin')}</Button>}
              {publish && item.release_stage !== 'archived' && <Button variant="secondary"
                onClick={() => release(item, 'archive')} disabled={write.busy}>{t('archive')}</Button>}
            </div>
            {publish && editable && <form className={styles.actions} onSubmit={(event) => {
              event.preventDefault();
              const local = schedules[item.edition_id];
              if (local) void release(item, 'schedule-approvals', { scheduled_for: `${local}:00+01:00` });
            }}>
              <label>{t('date')}<input type="datetime-local" required value={schedules[item.edition_id] || ''}
                onChange={(event) => setSchedules({ ...schedules, [item.edition_id]: event.target.value })} /></label>
              <Button type="submit" variant="secondary" disabled={write.busy}>{t('schedule')}</Button>
            </form>}
          </li>;
        })}
      </ul>
      <ShowMore resource={list} />
    </>}
  </section>;
}

function AnnouncementEditor({ initial, onSave, busy }) {
  const { t, language } = useCommsCopy();
  const [title, setTitle] = useState(initial?.editorial_title || '');
  const [assets, setAssets] = useState(initial?.attachments.join(', ') || '');
  const [translations, setTranslations] = useState(() => initial?.translations.length
    ? initial.translations.map(({ language, subject, message }) => ({ language, subject, message }))
    : [{ language, subject: '', message: '' }]);
  const [audiences, setAudiences] = useState(() => (initial?.criteria.length ? initial.criteria : [{ kind: 'public' }])
    .map((criterion) => ({ ...criterion, id: newKey(), roleText: criterion.roles?.join(', ') || '', eventText: criterion.events?.join(', ') || '' })));
  const updateTranslation = (lang, changes) => setTranslations((rows) => rows.map((row) => row.language === lang ? { ...row, ...changes } : row));
  const updateAudience = (id, changes) => setAudiences((rows) => rows.map((row) => row.id === id ? { ...row, ...changes } : row));
  return <form className={styles.card} onSubmit={(event) => {
    event.preventDefault();
    const body = {
      editorial_title: title, translations, attachments: split(assets),
      criteria: audiences.map(({ kind, roleText, eventText }) => ({
        kind, ...(kind === 'role' && { roles: split(roleText) }),
        ...(kind === 'event_participants' && { events: split(eventText) }),
      })),
      ...(initial && { replace_translations: true }),
    };
    void onSave(body);
  }}>
    <label>{t('title')}<input value={title} onChange={(event) => setTitle(event.target.value)} required maxLength={200} /></label>
    <fieldset className={styles.group}><legend>{t('translations')}</legend>
      {translations.map((row) => <fieldset key={row.language} className={styles.group} dir={row.language === 'ar' ? 'rtl' : 'ltr'}>
        <legend>{languages[row.language]}</legend>
        <label>{t('subject')}<input value={row.subject} required maxLength={200}
          onChange={(event) => updateTranslation(row.language, { subject: event.target.value })} /></label>
        <label>{t('message')}<textarea value={row.message} required
          onChange={(event) => updateTranslation(row.language, { message: event.target.value })} /></label>
        {translations.length > 1 && <Button variant="ghost"
          onClick={() => setTranslations(translations.filter((item) => item.language !== row.language))}>{t('remove')}</Button>}
      </fieldset>)}
      <div className={styles.actions}>
        {Object.entries(languages).filter(([lang]) => !translations.some((row) => row.language === lang)).map(([lang, label]) =>
          <Button key={lang} variant="secondary" onClick={() => setTranslations([...translations, { language: lang, subject: '', message: '' }])}>
            {t('add')} {label}
          </Button>)}
      </div>
    </fieldset>
    <fieldset className={styles.group}><legend>{t('audiences')}</legend>
      {audiences.map((row, index) => <fieldset key={row.id} className={styles.group}>
        <legend>{t('audiences')} {index + 1}</legend>
        <label>{t('audiences')}<select value={row.kind} onChange={(event) => updateAudience(row.id, { kind: event.target.value })}>
          {audienceKinds.map((kind) => <option value={kind} key={kind}>{t(kind)}</option>)}
        </select></label>
        {row.kind === 'role' && <label>{t('roles')}<input required value={row.roleText}
          onChange={(event) => updateAudience(row.id, { roleText: event.target.value })} /></label>}
        {row.kind === 'event_participants' && <label>{t('events')}<input required value={row.eventText}
          onChange={(event) => updateAudience(row.id, { eventText: event.target.value })} /></label>}
        {audiences.length > 1 && <Button variant="ghost"
          onClick={() => setAudiences(audiences.filter((item) => item.id !== row.id))}>{t('remove')}</Button>}
      </fieldset>)}
      <Button variant="secondary" onClick={() => setAudiences([...audiences, { id: newKey(), kind: 'public', roleText: '', eventText: '' }])}>
        {t('add')}
      </Button>
    </fieldset>
    <label>{t('assets')}<input value={assets} onChange={(event) => setAssets(event.target.value)} /></label>
    <Button type="submit" disabled={busy}>{t('save')}</Button>
  </form>;
}
