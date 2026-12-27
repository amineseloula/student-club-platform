import { label } from './labels';
import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../../context/useAuth';
import { useIdentityCopy } from '../../../context/useIdentityCopy';
import { hasScope } from '../../../pages/Identity/workspaceHooks';
import { createContentApi, uploadSelected, contentScopes } from '../../../services/contentApi';
import { MediaManagement, PartnerManagement } from './ManagementForms';
import './workspace.css';

const blank = { content_item_id: '', content_kind: 'article', slug: '', section_purpose: 'mission', event_id: '', partner_id: '' };
export default function ContentMediaWorkspace() {
  const { api, account } = useAuth();
  const client = useMemo(() => createContentApi({ transport: api.content }), [api]);
  const { language: interfaceLanguage } = useIdentityCopy();
  const t = (en, fr, ar) => ({ fr, ar }[interfaceLanguage] || en);
  const [item, setItem] = useState(blank);
  const [release, setRelease] = useState('');
  const [revisions, setRevisions] = useState([]);
  const [pins, setPins] = useState({});
  const [language, setLanguage] = useState('en');
  const [data, setData] = useState(null);
  const [refresh, setRefresh] = useState(0);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [selectedTab, setTab] = useState(null);
  const [preview, setPreview] = useState(null);
  const id = item.content_item_id;
  const [editor,publisher,mediaManager,consentManager] = contentScopes.map(scope => hasScope(account,scope));
  const tab=selectedTab || (editor || publisher ? 'content' : 'media');
  const translation = revisions.find(row => row.language === language);
  const releases = data?.releases.filter((row) => row.item === id) || [];
  const selectedRelease = releases.find(row => row.id === release);
  useEffect(() => {
    const ctrl = new AbortController();
    client.workspace(ctrl.signal).then(rows => {
      if (ctrl.signal.aborted) return;
      setData(rows);
      setItem(previous => previous.content_item_id && !rows.items.some(i => i.content_item_id === previous.content_item_id)
        ? blank : previous);
      setRelease(previous => rows.releases.some(r => r.id === previous) ? previous : '');
    }).catch((e) => { if (!ctrl.signal.aborted) setError(e.code); });
    return () => ctrl.abort();
  }, [client, refresh]);
  useEffect(() => {
    const ctrl = new AbortController();
    if (id && editor) client.listRevisions(id, ctrl.signal).then(rows => {
      if (!ctrl.signal.aborted) setRevisions(rows);
    }).catch((e) => {
      if (!ctrl.signal.aborted) { setRevisions([]); setPins({}); setError(e.code); }
    });
    return () => ctrl.abort();
  }, [id, editor, client, refresh]);
  function select(row) {
    setItem(row || blank); setRevisions([]); setPins({}); setRelease(''); setPreview(null);
  }
  async function run(fn) {
    setBusy(true); setError(''); setMessage('');
    try {
      const value = await fn();
      setMessage(t('Saved', 'Enregistré', 'تم الحفظ')); setPreview(null); setRefresh((n) => n + 1);
      return value;
    } catch (failure) {
      setError(failure.code || failure.message);
      if ([403, 409].includes(failure.status) || failure.code === 'forbidden' || failure.code === 'conflict') {
        setPreview(null);
        setRefresh(n => n + 1);
      }
    } finally { setBusy(false); }
  }
  function field(key, value) { setItem((old) => ({ ...old, [key]: value })); }
  function submit(fn) { return (event) => { event.preventDefault(); const values = Object.fromEntries(new FormData(event.currentTarget)); void run(() => fn(values)); }; }
  return <main className="cms-workspace">
    <h1>{t('Content and media', 'Contenu et médias', 'المحتوى والوسائط')}</h1>
    <nav>{[['content',t('Content', 'Contenu', 'المحتوى')],['partners',t('Partners', 'Partenaires', 'الشركاء')],['media',t('Media and consent', 'Médias et consentement', 'الوسائط والموافقات')]].filter(([key]) => key === 'content' ? editor || publisher : key === 'partners' ? editor : editor || mediaManager || consentManager).map(([key,label]) =>
      <button key={key} aria-pressed={tab === key} onClick={() => setTab(key)}>{label}</button>)}</nav>
    {error && <p role="alert">{error} <button onClick={() => setRefresh((n) => n + 1)}>{t('Reload','Recharger','إعادة التحميل')}</button></p>}
    {message && <p role="status">{message}</p>}
    {!data && !error && <p role="status">{t('Loading…','Chargement…','جار التحميل…')}</p>}
    {data && <fieldset disabled={busy}>
      {tab === 'content' && <>
        <label>{t('Existing item','Élément existant','المحتوى الحالي')}<select value={id} onChange={(e) => select(data.items.find((row) => row.content_item_id === e.target.value))}>
          <option value="">{t('New item','Nouvel élément','محتوى جديد')}</option>{data.items.map((row) => <option key={row.content_item_id} value={row.content_item_id}>{row.slug || row.content_item_id}</option>)}
        </select></label>
        {editor && <form onSubmit={submit(async () => {
          const saved = await client.upsertContentItem({ content_item_id: id || null, content_kind: item.content_kind, slug: item.slug,
            section_purpose: item.content_kind === 'section' ? item.section_purpose : null,
            event_id: item.event_id || null, partner_id: item.partner_id || null });
          setItem({ ...item, content_item_id: saved.content_item_id });
        })}>
          <label>{label(interfaceLanguage,"Slug")}<input required pattern="[a-z0-9][a-z0-9-]+" value={item.slug || ''} onChange={(e) => field('slug', e.target.value)} /></label>
          <label>{t('Kind','Type','النوع')}<select value={item.content_kind} onChange={(e) => field('content_kind',e.target.value)}>{['article','news','section','faq','album','partner_presentation'].map((k) => <option key={k} value={k}>{label(interfaceLanguage,k)}</option>)}</select></label>
          {item.content_kind === 'section' && <label>{label(interfaceLanguage,"Section")}<select value={item.section_purpose} onChange={(e) => field('section_purpose', e.target.value)}>{['home','mission','objectives','contact','about'].map((k) => <option key={k} value={k}>{label(interfaceLanguage,k)}</option>)}</select></label>}
          {item.content_kind === 'album' && <label>{label(interfaceLanguage,"Event ID")}<input value={item.event_id || ''} onChange={(e) => field('event_id',e.target.value)} /></label>}
          {item.content_kind === 'partner_presentation' && <label>{label(interfaceLanguage,"Partner")}<select required value={item.partner_id || ''} onChange={(e) => field('partner_id',e.target.value)}><option />{data.partners.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></label>}
          <button>{t('Save item','Enregistrer l’élément','حفظ المحتوى')}</button>
        </form>}
        {editor && id && <>
          <form key={[id,language,translation?.content_revision_id].join('/')} onSubmit={submit(async (v) => {
            const revision = await client.addRevision(id, { ...v, language, expected_version: translation?.version_number ?? 0 });
            setPins(current => ({ ...current, [language]: revision.content_revision_id }));
          })}>
            <h2>{t('Translation','Traduction','الترجمة')}</h2>
            <label>{t('Language','Langue','اللغة')}<select value={language} onChange={(e) => setLanguage(e.target.value)}>{['en','fr','ar'].map((l) => <option key={l}>{l}</option>)}</select></label>
            <label>{t('Title','Titre','العنوان')}<input name="title" defaultValue={translation?.title || ''} required maxLength="240" dir={language==='ar'?'rtl':'ltr'} /></label>
            <label>{t('Summary','Résumé','الملخص')}<input name="summary" defaultValue={translation?.summary || ''} dir="auto" /></label>
            <label>{t('Body','Texte','النص')}<textarea name="body" defaultValue={translation?.body || ''} dir={language==='ar'?'rtl':'ltr'} /></label>
            <button>{t('Save revision','Enregistrer la révision','حفظ النسخة')}</button>
          </form>
          <form onSubmit={submit((v) => client.restoreRevision(v.revision,{ restoration_note: v.note }))}>
            <h2>{t('Revision history','Historique des révisions','سجل النسخ')}</h2>
            <label>{label(interfaceLanguage,"Revision")}<select name="revision" required>{revisions.map((r) => <option key={r.content_revision_id} value={r.content_revision_id}>{r.language} · {r.version_number} · {r.title}</option>)}</select></label>
            <label>{t('Reason','Motif','السبب')}<input name="note" required minLength="3" /></label><button>{t('Restore as new revision','Restaurer comme nouvelle révision','استعادة كنسخة جديدة')}</button>
          </form>
          <form onSubmit={submit(async (v) => {
            const next = await client.createRelease(id,{ revision_ids: Object.values(pins).filter(v => v && v !== 'omit'), omit_languages: Object.keys(pins).filter(l => pins[l] === 'omit'), visibility: v.visibility, proposed_slug: v.address || null, featured: !!v.featured,
              related_article_ids: v.related ? [v.related] : [], embed_asset_ids: v.asset ? [v.asset] : [] });
            setRelease(next.content_release_id);
          })}>
            <h2>{t('Release wording','Versions à publier','نسخ النشر')}</h2>
            {['en','fr','ar'].map((l) => <label key={l}>{l.toUpperCase()}<select value={pins[l] || ''} onChange={(e) => setPins({ ...pins,[l]: e.target.value })}>
              <option value="">{t('Keep published selection','Garder la version publiée','الاحتفاظ بالنسخة المنشورة')}</option>
              <option value="omit">{t('Remove translation','Retirer la traduction','حذف الترجمة')}</option>
              {revisions.filter((r) => r.language === l).map((r) => <option key={r.content_revision_id} value={r.content_revision_id}>{r.version_number} · {r.title}</option>)}</select></label>)}
            <label>{t('New URL slug on publication (optional)','Nouvelle adresse à la publication (facultatif)','رابط جديد عند النشر (اختياري)')}<input name="address" pattern="[a-z0-9][a-z0-9-]+" maxLength={120} /></label>
            <label>{label(interfaceLanguage,"Visibility")}<select name="visibility"><option value="public">{label(interfaceLanguage,"public")}</option><option value="restricted">{label(interfaceLanguage,"restricted")}</option></select></label>
            <label>{label(interfaceLanguage,"Featured")}<input type="checkbox" name="featured" /></label>
            <label>{label(interfaceLanguage,"Related article")}<select name="related"><option />{data.items.filter((i) => i.content_kind === 'article' && i.content_item_id !== id).map((i) => <option key={i.content_item_id} value={i.content_item_id}>{i.slug}</option>)}</select></label>
            <label>{label(interfaceLanguage,"Embed / logo")}<select name="asset"><option />{data.assets.filter((a) => a.purpose === 'site_media' && !a.deleted).map((a) => <option key={a.id}>{a.id}</option>)}</select></label>
            <button disabled={!Object.values(pins).some(v => v && v !== 'omit')}>{t('Create draft release','Créer un brouillon','إنشاء مسودة نشر')}</button>
          </form>
        </>}
        {id && <section><label>{t('Release','Publication','الإصدار')}<select value={release} onChange={(e) => setRelease(e.target.value)}><option />{releases.map((r) => <option key={r.id} value={r.id}>{r.stage} · {r.id}</option>)}</select></label>
          {selectedRelease && publisher && <><form onSubmit={submit((v) => client.scheduleRelease(release,new Date(v.due).toISOString()))}>
            <label>{t('Publication time','Date de publication','وقت النشر')}<input type="datetime-local" name="due" required /></label>
            <button>{t('Schedule','Planifier','جدولة')}</button></form>
            {selectedRelease?.stage === 'scheduled' && <>
              <p>{t('Scheduled publication','Publication programmée','موعد النشر')} <time dateTime={selectedRelease.scheduled_for}>{new Date(selectedRelease.scheduled_for).toISOString()}</time></p>
              <button disabled={!selectedRelease.schedule_generation} onClick={() => run(() => client.approveSchedule(release,selectedRelease.schedule_generation))}>{t('Approve schedule', 'Approuver la date', 'اعتماد الجدولة')}</button>
            </>}
            {selectedRelease?.proposed_slug && <p>{label(interfaceLanguage,"Slug")} · {selectedRelease.proposed_slug}</p>}
            <button onClick={() => run(() => client.publishRelease(release))}>{t('Publish','Publier','نشر')}</button>
            <button onClick={() => run(() => client.archiveRelease(release))}>{t('Archive / cancel','Archiver / annuler','أرشفة / إلغاء')}</button></>}
          {selectedRelease && editor && <button onClick={() => client.previewRelease(release).then(setPreview).catch((e) => setError(e.code))}>{t('Preview','Aperçu','معاينة')}</button>}
          {selectedRelease && preview?.content_release_id === release && preview.schedule_generation === selectedRelease?.schedule_generation && <section>
            {preview.embed_asset_ids?.map(assetId=><p key={assetId}>{t('Embedded media','Média intégré','وسائط مضمنة')} · {assetId}</p>)}
            {data.placements.filter(row=>row.release===release).map(row=><p key={row.display_order}>
              {row.display_order} · {row.media_asset_id} {row.is_cover && label(interfaceLanguage,'Cover')}
              {' '}{Object.values(row.captions || {}).filter(Boolean).join(' · ') || row.caption}
            </p>)}
            {preview.wording.map(variant=><article key={variant.content_revision_id} lang={variant.language} dir={variant.direction}>
              <h3>{variant.title}</h3><p>{variant.summary}</p><p style={{whiteSpace:'pre-line'}}>{variant.body}</p>
            </article>)}
          </section>}
        </section>}
      </>}
      {tab === 'partners' && <PartnerManagement {...{data,client,submit,interfaceLanguage}} />}
      {tab === 'media' && <MediaManagement {...{data,client,submit,run,release,uploadSelected,editor,mediaManager,consentManager,interfaceLanguage}} />}
    </fieldset>}
  </main>;
}
