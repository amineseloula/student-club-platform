import { useEffect, useRef, useState } from 'react';
import BoardLayout from '../../components/BoardLayout/BoardLayout';
import MemberLayout from '../../components/MemberLayout/MemberLayout';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { CLUB_TIME_ZONE, dateLabel } from './clubCalendar';
import { nextCursor } from '../../services/identityApi';
import styles from './VerificationPages.module.css';

function usePage(load, revision) {
  const [page, setPage] = useState(null);
  const [error, setError] = useState('');
  const [loadingMore, setLoadingMore] = useState(false);
  useEffect(() => {
    const controller = new AbortController();
    const timer = window.setTimeout(() => {
      setError('');
      void load('', controller.signal).then(setPage, (failure) => {
        if (failure.name !== 'AbortError') setError(failure.code || 'unavailable');
      });
    });
    return () => { window.clearTimeout(timer); controller.abort(); };
  }, [load, revision]);
  const cursor = page && nextCursor(page);
  const more = async () => {
    setLoadingMore(true);
    setError('');
    try {
      const next = await load(cursor);
      setPage({ ...next, items: [...page.items, ...next.items] });
    } catch (failure) {
      setError(failure.code || 'unavailable');
    } finally {
      setLoadingMore(false);
    }
  };
  return { items: page?.items, error, cursor, more, loadingMore };
}

function Records({ list, children, retry }) {
  const { t, message } = useIdentityCopy();
  return <>
    {list.error && <p role="alert">{message(list.error)} <button type="button" onClick={retry}>{t.retry}</button></p>}
    {!list.items && !list.error && <p role="status">{t.busy}</p>}
    {list.items?.length === 0 && <p>{t.none}</p>}
    {list.items?.map(children)}
    {list.cursor && <button type="button" disabled={list.loadingMore} onClick={list.more}>{t.next}</button>}
  </>;
}

function useCommandKey() {
  const previous = useRef(null);
  return {
    forBody(body) {
      const fingerprint = JSON.stringify(body);
      if (previous.current?.fingerprint !== fingerprint) {
        previous.current = { fingerprint, id: crypto.randomUUID() };
      }
      return previous.current.id;
    },
    reset() { previous.current = null; },
  };
}

export function StudentVerificationPage() {
  const { api, account, reload } = useAuth();
  const { language, t, message } = useIdentityCopy();
  const [revision, setRevision] = useState(0);
  const [options, setOptions] = useState(null);
  const [optionsError, setOptionsError] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const history = usePage(api.verificationHistory, revision);
  const assignments = usePage(api.identifiers, revision);
  const commandKey = useCommandKey();
  const refresh = () => setRevision((current) => current + 1);

  useEffect(() => {
    const controller = new AbortController();
    void reload();
    void api.verificationOptions(language, controller.signal).then((values) => {
      setOptions(values);
      setOptionsError('');
    }, (failure) => {
      if (failure.name !== 'AbortError') setOptionsError(failure.code || 'unavailable');
    });
    return () => controller.abort();
  }, [api, language, reload, revision]);

  async function submit(event) {
    event.preventDefault();
    const form = event.currentTarget;
    const data = new FormData(form);
    const body = {
      submitted_identifier: data.get('identifier'),
      evidence_description: data.get('evidence'),
      program_id: data.get('program') || null,
      study_level_id: data.get('level') || null,
    };
    setBusy(true);
    setError('');
    setNotice('');
    try {
      await api.submitVerification({ ...body, idempotency_key: commandKey.forBody(body) });
      commandKey.reset();
      form.reset();
      setNotice('received');
      refresh();
    } catch (failure) {
      setError(failure.code || 'unavailable');
      if (failure.status === 401 || failure.status === 403) void reload();
    } finally {
      setBusy(false);
    }
  }

  async function withdraw(id) {
    setBusy(true);
    setError('');
    setNotice('');
    try {
      await api.withdrawVerification(id);
      setNotice('withdrawnNotice');
      refresh();
    } catch (failure) {
      setError(failure.code || 'unavailable');
      if (failure.status === 401 || failure.status === 403) void reload();
    } finally {
      setBusy(false);
    }
  }

  const pending = history.items?.some((item) => item.status === 'pending');
  const sidebarProps = { statusCard: { title: t.member, status: account.active_membership ? t.memberActive : t.memberInactive } };
  return <MemberLayout activePage="profile" breadcrumbTitle={t.student} sidebarProps={sidebarProps}
    headerProps={{ roleBadge: t.account, userRole: t.account }}><div className={styles.container}>
    <h1>{t.student}</h1>
    <p>{account.student_verified ? t.verified : t.unverified}</p>
    <p><a href="#/membre/profil">{t.profile}</a></p>
    <section className={styles.card}>
      <h2>{account.student_verified ? t.correction : t.submit}</h2>
      {optionsError && <p role="alert">{message(optionsError)} <button type="button" onClick={refresh}>{t.retry}</button></p>}
      {error && <p role="alert">{message(error)}</p>}
      {notice && <p role="status">{t[notice]}</p>}
      {!options && !optionsError && <p role="status">{t.busy}</p>}
      {options && !optionsError && !pending && <form className={styles.form} onSubmit={submit}>
        <label>{t.identifier}<input name="identifier" required maxLength={120} dir="ltr" /></label>
        <label>{t.evidence}<textarea name="evidence" required maxLength={2000} rows={4} /></label>
        <label>{t.program}<select name="program"><option value="">{t.optional}</option>
          {options.programs.map(({ id, label }) => <option key={id} value={id}>{label}</option>)}</select></label>
        <label>{t.level}<select name="level"><option value="">{t.optional}</option>
          {options.study_levels.map(({ id, label }) => <option key={id} value={id}>{label}</option>)}</select></label>
        <button type="submit" disabled={busy}>{busy ? t.busy : t.submit}</button>
      </form>}
    </section>
    <section className={styles.card}>
      <h2>{t.history}</h2>
      <Records list={history} retry={refresh}>{(item) => <article key={item.id}>
        <strong>{t[item.status] || item.status}</strong> · <bdi>{item.submitted_identifier}</bdi>
        <p>{new Date(item.submitted_at).toLocaleDateString(language, { timeZone: CLUB_TIME_ZONE })}</p>
        {item.finding_basis && <p>{item.finding_basis}</p>}
        {item.status === 'pending' && <button type="button" disabled={busy} onClick={() => withdraw(item.id)}>
          {t.withdrawRequest}
        </button>}
      </article>}</Records>
    </section>
    <section className={styles.card}>
      <h2>{t.identifiers}</h2>
      <Records list={assignments} retry={refresh}>{(item) => <article key={item.id}>
        <bdi>{item.identifier}</bdi> · <time dateTime={item.valid_from}>{new Date(item.valid_from).toLocaleDateString(language, { timeZone: CLUB_TIME_ZONE })}</time>
        {item.valid_until && <> – <time dateTime={item.valid_until}>{new Date(item.valid_until).toLocaleDateString(language, { timeZone: CLUB_TIME_ZONE })}</time></>}
      </article>}</Records>
    </section>
  </div></MemberLayout>;
}

function ReviewItem({ item, decided }) {
  const { api, reload } = useAuth();
  const { t, language, message } = useIdentityCopy();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const commandKey = useCommandKey();

  async function submit(event) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const body = { finding: event.nativeEvent.submitter.value, finding_basis: data.get('basis') };
    setBusy(true);
    setError('');
    try {
      await api.decideVerification(item.id, { ...body, idempotency_key: commandKey.forBody(body) });
      decided();
    } catch (failure) {
      setError(failure.code || 'unavailable');
      if (failure.status === 401 || failure.status === 403) void reload();
    } finally {
      setBusy(false);
    }
  }

  return <article className={styles.card}>
    <h2><bdi>{item.submitted_identifier}</bdi></h2>
    <p>{dateLabel(item.submitted_at, language)}</p>
    {item.program_label && <p>{t.program} · {item.program_label}</p>}
    {item.study_level_label && <p>{t.level} · {item.study_level_label}</p>}
    <p>{item.evidence_description}</p>
    {error && <p role="alert">{message(error)}</p>}
    <form className={styles.form} onSubmit={submit}>
      <label>{t.basis}<textarea name="basis" required maxLength={2000} rows={3} /></label>
      <div className={styles.actions}>
        <button type="submit" disabled={busy} value="verified">{t.approve}</button>
        <button type="submit" disabled={busy} value="rejected">{t.reject}</button>
      </div>
    </form>
  </article>;
}

export function BoardVerificationPage() {
  const { api } = useAuth();
  const { t } = useIdentityCopy();
  const [revision, setRevision] = useState(0);
  const list = usePage(api.reviewQueue, revision);
  return <BoardLayout activePage="verifications" breadcrumbTitle={t.review} statusCard={{ title: t.review, status: t.mfaVerified }}>
    <div className={styles.container}>
      <h1>{t.review}</h1>
      {revision > 0 && <p role="status">{t.decided}</p>}
      <Records list={list} retry={() => setRevision((current) => current + 1)}>
        {(item) => <ReviewItem key={item.id} item={item} decided={() => setRevision((current) => current + 1)} />}
      </Records>
    </div>
  </BoardLayout>;
}
