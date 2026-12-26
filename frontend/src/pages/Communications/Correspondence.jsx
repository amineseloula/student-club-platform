import { useCallback, useState } from 'react';
import Button from '../../components/Button/Button';
import { useAuth } from '../../context/useAuth';
import { hasScope, useMutation, usePages, useResource } from '../Identity/workspaceHooks';
import { CommunicationError, ResourceState, ShowMore } from './CommunicationPanel';
import { useCommsCopy } from './communicationCopy';
import { commsScopes, patch, post, query, useComms, useCommsWrite } from './communicationState';
import styles from './Communications.module.css';

const stages = ['open', 'in_progress', 'awaiting_reply', 'resolved', 'closed'];
const paths = '/staff/contact-conversations';

export function ContactInquiry() {
  const { request } = useComms(true);
  const { t } = useCommsCopy();
  const [receipt, setReceipt] = useState(null);
  const mutation = useMutation();
  return <section className={styles.publicWorkspace}>
    <h1>{t('contact')}</h1>
    <CommunicationError error={mutation.error} />
    {receipt ? <div role="status" className={styles.card}>
      <h2>{t('received')}</h2>
      <p>{t('reference')} <code>{receipt.reference}</code></p>
      <Button onClick={() => setReceipt(null)}>{t('contact')}</Button>
    </div> : <form className={styles.card} onSubmit={(event) => {
      event.preventDefault();
      const data = new FormData(event.currentTarget);
      const input = Object.fromEntries(['name', 'reply_address', 'subject', 'message'].map((key) => [key, data.get(key)]));
      void mutation.run('contact', { ...input, consent: data.has('consent') },
        (body) => request('/contact-inquiries', post(body)), setReceipt);
    }}>
      <label>{t('name')}<input name="name" required maxLength={120} autoComplete="name" /></label>
      <label>{t('address')}<input name="reply_address" type="email" required maxLength={254} autoComplete="email" /></label>
      <label>{t('subject')}<input name="subject" required maxLength={200} /></label>
      <label>{t('message')}<textarea name="message" required maxLength={4000} /></label>
      <label className={styles.check}><input type="checkbox" name="consent" required /> {t('consent')}</label>
      <Button type="submit" disabled={mutation.busy}>{t('send')}</Button>
    </form>}
  </section>;
}

export function StaffCorrespondence({ params, review = false }) {
  const { t } = useCommsCopy();
  const { request, reload } = useComms();
  const { account } = useAuth();
  const canReply = hasScope(account, commsScopes.reply);
  const [stage, setStage] = useState('');
  const id = params?.id;
  const load = useCallback((cursor, signal) => request(paths + query(cursor, { stage }), { signal }), [stage, request]);
  const threads = usePages(load, reload, !id && !review);
  return <section className={styles.workspace}>
    <h1>{t(review ? 'manual' : 'inbox')}</h1>
    {(id || review) && <Button href="#/bureau/messages" variant="secondary">{t('inbox')}</Button>}
    {!id && !review && <>
      <div className={styles.actions}>
        <Button href="#/bureau/messages/revision" variant="secondary">{t('manual')}</Button>
        <label>{t('state')}<select value={stage} onChange={(event) => setStage(event.target.value)}>
          <option value="">{t('all')}</option>
          {stages.map((value) => <option key={value} value={value}>{t(value)}</option>)}
        </select></label>
      </div>
      <ResourceState resource={threads} empty={!threads.page?.items.length} />
      <ul className={styles.records}>
        {threads.page?.items.map((item) => <li key={item.conversation_id} className={styles.card}>
          <h2><a href={`#/bureau/messages/${item.conversation_id}`}>{item.subject}</a></h2>
          <p>{item.contact_name} · {t(item.handling_stage)} · {item.my_unread_count} {t('unread').toLowerCase()}</p>
        </li>)}
      </ul>
      <ShowMore resource={threads} />
    </>}
    {id && <Conversation key={id} id={id} canReply={canReply} />}
    {review && <ManualReview canReply={canReply} />}
  </section>;
}

function Conversation({ id, canReply }) {
  const { t, language } = useCommsCopy();
  const { request, reload } = useComms();
  const [message, setMessage] = useState('');
  const path = `${paths}/${encodeURIComponent(id)}`;
  const load = useCallback((signal) => request(path, { signal }), [path, request]);
  const detail = useResource(load, reload);
  const write = useCommsWrite();
  const reply = useMutation(reload);
  const thread = detail.data;
  const latest = thread?.items.at(-1)?.item_id;
  return <>
    <ResourceState resource={detail} />
    <CommunicationError error={write.error || reply.error} />
    {thread && <article className={styles.card}>
      <h2>{thread.subject}</h2>
      <p>{thread.contact_name} · {thread.reply_address}</p>
      <div className={styles.actions}>
        <span>{t(thread.handling_stage)}</span>
        {latest && latest !== thread.my_read_progress?.last_read_item_id && <Button variant="secondary" disabled={write.busy}
          onClick={() => write.run(async () => {
            await request(`${path}/reads`, post({ last_read_item_id: latest }));
            detail.refresh();
          })}>{t('read')}</Button>}
        {canReply && <label>{t('state')}<select value={thread.handling_stage} disabled={write.busy} onChange={(event) => {
          const handling_stage = event.target.value;
          void write.run(async () => {
            await request(`${path}/status`, patch({ handling_stage, expected_stage: thread.handling_stage }));
            detail.refresh();
          });
        }}>{stages.map((value) => <option key={value} value={value}>{t(value)}</option>)}</select></label>}
      </div>
      <ol className={styles.records}>
        {thread.items.map((item) => <li key={item.item_id} className={styles.message}>
          <div>{t(item.direction)} · <time dateTime={item.recorded_at}>{new Date(item.recorded_at).toLocaleString(language)}</time></div>
          <p className={styles.prose} dir="auto">{item.message}</p>
          {item.external_correspondent && <p dir="auto">{item.external_correspondent}</p>}
          {item.attempts.filter((attempt) => attempt.resolved_at).map((attempt) => <p key={attempt.attempt_id}>
            {t(attempt.outcome)} · {new Date(attempt.resolved_at).toLocaleString(language)} · {attempt.resolution_note}
            {attempt.resolver_actor_id && <> · {t('reviewer')} <bdi>{attempt.resolver_actor_id}</bdi></>}
          </p>)}
          {item.attempts.flatMap((attempt) => attempt.transport_attempts).map((attempt) =>
            <p key={attempt.number}>{attempt.number}. {t(attempt.outcome)}</p>)}
          {item.delivery_finding && <p>{t(item.delivery_finding)}</p>}
        </li>)}
      </ol>
      {canReply && <form className={styles.group} onSubmit={(event) => {
        event.preventDefault();
        void reply.run(id, { message, expected_stage: thread.handling_stage },
          (body) => request(`${path}/replies`, post(body)), () => { setMessage(''); detail.refresh(); });
      }}>
        <label>{t('outbound')}<textarea required maxLength={4000} value={message}
          onChange={(event) => setMessage(event.target.value)} /></label>
        <Button type="submit" disabled={reply.busy}>{t('send')}</Button>
      </form>}
      <Button variant="secondary" onClick={detail.refresh}>{t('refresh')}</Button>
    </article>}
  </>;
}

function ManualReview({ canReply }) {
  const { t } = useCommsCopy();
  const { request, reload } = useComms();
  const load = useCallback((signal) => request(`${paths}/manual-reviews`, { signal }), [request]);
  const reviews = useResource(load, reload);
  const write = useCommsWrite();
  function resolve(id, body) {
    return write.run(async () => {
      await request(`${paths}/manual-reviews/${id}/resolve`, post(body));
      reviews.refresh();
    });
  }
  return <>
    <ResourceState resource={reviews} empty={!reviews.data?.length} />
    <CommunicationError error={write.error} />
    <ul className={styles.records}>
      {reviews.data?.map((item) => <li key={item.attempt_id} className={styles.card}>
        <h2 dir="auto">{item.external_message_ref}</h2>
        <p className={styles.prose} dir="auto">{item.message}</p>
        <p dir="auto">{t(item.correlation_evidence)}</p>
        <p>{t('provider')} <bdi>{item.provider_namespace}</bdi></p>
        {item.sender && <p>{t('sender')} <bdi>{item.sender}</bdi></p>}
        {item.in_reply_to_ref && <p>{t('replyRef')} <bdi>{item.in_reply_to_ref}</bdi></p>}
        {item.conversation_id && <a href={'#/bureau/messages/' + item.conversation_id}>{t('thread')} {item.conversation_id}</a>}
        {canReply && <form className={styles.group} onSubmit={(event) => {
          event.preventDefault();
          const form = new FormData(event.currentTarget);
          const note = form.get('note');
          void resolve(item.attempt_id, { resolution: 'attach', conversation_id: form.get('conversation'),
            ...(note && { message: note }) });
        }}>
          <label>{t('thread')}<input required name="conversation" dir="ltr" /></label>
          <label>{t('note')}<textarea name="note" maxLength={4000} /></label>
          <div className={styles.actions}>
            <Button type="submit" disabled={write.busy}>{t('attach')}</Button>
            <Button variant="secondary" onClick={(event) => resolve(item.attempt_id, { resolution: 'dismiss', message: event.currentTarget.form.elements.note.value || undefined })}
              disabled={write.busy}>{t('dismiss')}</Button>
          </div>
        </form>}
      </li>)}
    </ul>
  </>;
}
