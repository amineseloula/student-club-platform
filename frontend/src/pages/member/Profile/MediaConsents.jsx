import { useEffect, useMemo, useState } from 'react';
import { createContentApi } from '../../../services/contentApi';
import styles from './ProfilePage.module.css';

const labels = {
  en: ['My media consents','Reason for withdrawal','Withdraw consent','Consent withdrawn','Retry'],
  fr: ['Mes consentements médias','Motif du retrait','Retirer mon consentement','Consentement retiré','Réessayer'],
  ar: ['موافقاتي على استخدام الوسائط','سبب السحب','سحب الموافقة','تم سحب الموافقة','إعادة المحاولة'],
};

export default function MediaConsents({ transport, language }) {
  const api = useMemo(() => createContentApi({transport}), [transport]);
  const [rows,setRows] = useState([]);
  const [retry,setRetry] = useState(0);
  const [error,setError] = useState('');
  const [busy,setBusy] = useState(false);
  const [saved,setSaved] = useState(false);
  const t = labels[language] || labels.en;

  useEffect(() => {
    const controller = new AbortController();
    api.myConsents(controller.signal).then(data => {
      if (!controller.signal.aborted) { setRows(data); setError(''); }
    }).catch(failure => { if (!controller.signal.aborted) setError(failure.code); });
    return () => controller.abort();
  }, [api,retry]);

  async function withdraw(event,id) {
    event.preventDefault();
    const evidence = new FormData(event.currentTarget).get('evidence');
    setBusy(true);
    setSaved(false);
    try {
      await api.withdrawConsent(id,{affected_scope:'all',evidence_description:evidence});
      setSaved(true);
      setRetry(n=>n+1);
    } catch (failure) { setError(failure.code); } finally { setBusy(false); }
  }

  if (!rows?.length && !saved && !error) return null;
  return <section className={styles.statCard}><h2>{t[0]}</h2>
    {error && <p role="alert">{error} <button onClick={()=>setRetry(n=>n+1)}>{t[4]}</button></p>}
    {rows?.map(row => <form key={row.id} onSubmit={event=>withdraw(event,row.id)}>
      <p>{row.purpose} · {new Date(row.granted_at).toLocaleDateString(language)}</p>
      <label>{t[1]}<input name="evidence" minLength={3} maxLength={400} required /></label>
      <button disabled={busy}>{t[2]}</button>
    </form>)}
    {saved && <p role="status">{t[3]}</p>}
  </section>;
}
