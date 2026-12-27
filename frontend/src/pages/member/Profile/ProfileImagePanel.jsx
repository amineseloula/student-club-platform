import { useEffect, useMemo, useState } from 'react';
import { createContentApi, uploadSelected } from '../../../services/contentApi';
import styles from './ProfilePage.module.css';

const labels = {
  en: ['Profile photo','Upload an image','Your images','Assign photo','Remove photo','No photo assigned','Photo unavailable','Refresh','Awaiting clearance','Saved','Loading…','Choose an image','The assignment changed. Refresh to continue.'],
  fr: ['Photo de profil','Choisir une image','Vos images','Affecter la photo','Retirer la photo','Aucune photo assignée','Photo indisponible','Actualiser','En attente de validation','Enregistré','Chargement…','Sélectionner une image','La photo a changé. Actualisez avant de continuer.'],
  ar: ['صورة الملف الشخصي','تحميل صورة','صورك','تعيين الصورة','إزالة الصورة','لم يتم تعيين صورة','الصورة غير متاحة','تحديث','بانتظار الموافقة','تم الحفظ','جار التحميل…','اختر صورة','تغيّرت الصورة. حدّث البيانات للمتابعة.'],
};

export default function ProfileImagePanel({ transport, language }) {
  const client = useMemo(() => createContentApi({ transport }), [transport]);
  const copy = labels[language] || labels.en;
  const [version, refresh] = useState(0);
  const [state, setState] = useState(null);
  const [selection, select] = useState('');
  const [busy, setBusy] = useState(false);
  const [feedback, setFeedback] = useState('');
  const current = state?.version === version && state.client === client ? state : null;

  useEffect(() => {
    const controller = new AbortController();
    const { signal } = controller;
    let url;
    async function load() {
      const [assignment, assets] = await Promise.all([client.getMyProfileImage(signal), client.profileAssets(signal)]);
      if (assignment?.available) {
        const { handle } = await client.requestMediaAccess(assignment.media_asset_id, 'profile');
        const blob = await client.redeem(handle, signal);
        if (!signal.aborted) url = URL.createObjectURL(blob);
      }
      if (!signal.aborted) setState({ version, client, assignment, assets, url });
    }
    load().catch(error => {
      if (!signal.aborted) setState({ version, client, error: error.code || 'unavailable' });
    });
    return () => { controller.abort(); if (url) URL.revokeObjectURL(url); };
  }, [client, version]);

  async function change(operation, message) {
    setBusy(true);
    setFeedback('');
    try {
      await operation();
      setFeedback(message);
      refresh(v => v + 1);
    } catch (error) {
      setFeedback(error.status === 409 ? copy[12] : error.code || error.message);
    } finally { setBusy(false); }
  }

  const selected = current?.assets?.find(asset => asset.id === selection);
  return <section className={styles.statCard} aria-label={copy[0]}>
    <h2>{copy[0]}</h2>
    {!current && <p role="status">{copy[10]}</p>}
    {current?.error && <p role="alert">{copy[6]} ({current.error})</p>}
    {current?.assets && <>
      {current.url ? <img src={current.url} width="96" height="96" alt={copy[0]} /> : <p>{current.assignment ? copy[6] : copy[5]}</p>}
      <label>{copy[1]}<input type="file" accept="image/png,image/jpeg" disabled={busy}
        onChange={event => {
          const file = event.target.files[0];
          if (file) void change(async () => select((await uploadSelected(client,file,'profile')).media_asset_id),copy[8]);
        }} /></label>
      <label>{copy[2]}<select value={selection} onChange={event => select(event.target.value)}>
        <option value="">{copy[11]}</option>
        {current.assets.map(asset => <option key={asset.id} value={asset.id}>{asset.clearance} · {asset.id.slice(-8)}</option>)}
      </select></label>
      <button disabled={busy || selected?.clearance !== 'cleared'} onClick={() => change(() =>
        client.setMyProfileImage({media_asset_id:selection,expected_assignment_id:current.assignment?.profile_image_assignment_id || null}),copy[9])}>{copy[3]}</button>
      {current.assignment && <button disabled={busy} onClick={() => change(() =>
        client.removeProfileImage(current.assignment.profile_image_assignment_id),copy[9])}>{copy[4]}</button>}
    </>}
    {feedback && <p role="status">{feedback}</p>}
    <button disabled={busy} onClick={() => refresh(v => v+1)}>{copy[7]}</button>
  </section>;
}
