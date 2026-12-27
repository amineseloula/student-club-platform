import { label } from './labels';
import { useState } from 'react';

export function PartnerManagement({ data, client, submit, interfaceLanguage }) {
  const [partner, setPartner] = useState('');
  const [sponsorshipId, setSponsorshipId] = useState('');
  const sponsorships = data.sponsorships.filter(row => row.partner_id === partner);
  const sponsorship = sponsorships.find(row => row.sponsorship_id === sponsorshipId);
  return <>
    <form key={partner} onSubmit={submit(async (v) => {const saved=await client.upsertPartner({...v,starts_on:v.starts_on||null,ends_on:v.ends_on||null, partner_id:partner || null});setPartner(saved.partner_id);})}>
      <h2>{label(interfaceLanguage,"Partners")}</h2><label>{label(interfaceLanguage,"Partner")}<select value={partner} onChange={(e)=>{setPartner(e.target.value);setSponsorshipId('');}}><option value="">{label(interfaceLanguage,"New")}</option>{data.partners.map((p)=><option key={p.id} value={p.id}>{p.name}</option>)}</select></label>
      <label>{label(interfaceLanguage,"Name")}<input name="recognized_name" defaultValue={data.partners.find(p=>p.id===partner)?.name || ''} required /></label><label>{label(interfaceLanguage,"Relationship")}<input name="relationship_description" defaultValue={data.partners.find(p=>p.id===partner)?.description || ''} /></label>
      <label>{label(interfaceLanguage,"Standing")}<select name="partner_standing" defaultValue={data.partners.find(p=>p.id===partner)?.standing || 'active'}><option value="active">{label(interfaceLanguage,"active")}</option><option value="inactive">{label(interfaceLanguage,"inactive")}</option><option value="archived">{label(interfaceLanguage,"archived")}</option></select></label>
      <label>{label(interfaceLanguage,"From")}<input type="date" name="starts_on" defaultValue={data.partners.find(p=>p.id===partner)?.starts_on || ''}/></label>
      <label>{label(interfaceLanguage,"Until")}<input type="date" name="ends_on" defaultValue={data.partners.find(p=>p.id===partner)?.ends_on || ''}/></label>
      <button>{label(interfaceLanguage,"Save partner")}</button>
    </form>
    {partner && <form key={'sponsorship-' + partner + sponsorshipId} onSubmit={submit(async (v)=>{
      const saved = await client.upsertSponsorship(partner,{...v,starts_on:v.starts_on||null,ends_on:v.ends_on||null,movement_id:v.movement_id||null,sponsorship_id:sponsorshipId||null});
      setSponsorshipId(saved.sponsorship_id);
    })}>
      <h2>{label(interfaceLanguage,"Sponsorship")}</h2><label>{label(interfaceLanguage,"Existing sponsorship ID")}<select value={sponsorshipId} onChange={event=>setSponsorshipId(event.target.value)}><option />{sponsorships.map(s=><option key={s.sponsorship_id} value={s.sponsorship_id}>{s.contribution_description}</option>)}</select></label>
      <label>{label(interfaceLanguage,"Contribution")}<input name="contribution_description" defaultValue={sponsorship?.contribution_description ?? ''} required /></label>
      <label>{label(interfaceLanguage,"From")}<input name="starts_on" type="date" defaultValue={sponsorship?.starts_on ?? ''}/></label><label>{label(interfaceLanguage,"Until")}<input name="ends_on" type="date" defaultValue={sponsorship?.ends_on ?? ''}/></label>
      <label>{label(interfaceLanguage,"Finance-authorized movement")}<input name="movement_id" /></label><button>{label(interfaceLanguage,"Save sponsorship")}</button>
    </form>}
  </>;
}

export function MediaManagement({ data,client,submit,run,release,uploadSelected,editor,mediaManager,consentManager,interfaceLanguage }) {
  const [selectedAsset,setAsset]=useState('');
  const asset = data.assets.some(row => row.id === selectedAsset) ? selectedAsset : '';
  const [file,setFile]=useState(null);
  const [person,setPerson]=useState('');
  const [subject,setSubject]=useState('');
  const [grant,setGrant]=useState('');
  const [reviews,setReviews]=useState(null);
  const reviewCopy = {
    en: ['Release','Use','Asset','Protected parent','Review','Confirm this target'],
    fr: ['Publication','Utilisation','Fichier','Parent protégé','Examen','Confirmer cette cible'],
    ar: ['الإصدار','الاستخدام','الملف','مرجع محمي','المراجعة','تأكيد هذا الهدف'],
  }[interfaceLanguage] || [];
  function reviewTitle(row) {
    return row.parent_visible
      ? [row.affected_use, row.parent_slug, row.visibility, row.parent_use_id].filter(Boolean).join(' · ')
      : reviewCopy[3] + ' · ' + row.publication_review_id;
  }
  const [consentRelease, setConsentRelease]=useState('');
  const [selectedAlbum, setAlbum] = useState(release || '');
  const [edits, setEdits] = useState(null);
  const [selectedGrant, setAccess] = useState('');
  const items = new Set(data.items.filter(i => i.content_kind === 'album').map(i => i.content_item_id));
  const albums = data.releases.filter(r => items.has(r.item));
  const current = albums.find(r => r.id === selectedAlbum);
  const album = current?.id || '';
  const grants = data.album_grants.filter(g => g.release === album);
  const access = grants.some(g => g.id === selectedGrant) ? selectedGrant : '';
  const live = current?.stage === 'published';
  const draft = current?.stage === 'draft';
  const visible = data.placements.filter(p => p.release === album);
  // Never rebase a selection onto a replacement that reused its placement ID.
  const changes = edits && edits.album === album && edits.version === current?.placement_version
    && edits.stage === current?.stage ? edits : null;
  const removed = changes?.removed || [];
  const placements = live ? visible.filter(p => !removed.includes(p.album_placement_id))
    : changes?.rows ?? visible.map(({media_asset_id, display_order, is_cover, captions, caption}) =>
      ({media_asset_id, display_order, is_cover, captions, caption}));

  function edit(change) {
    setEdits({ album, version: current.placement_version, stage: current.stage, ...change });
  }
  function setPlacements(rows) {
    edit({ rows });
  }
  function removePhoto(photo) {
    if (live) edit({ removed: [...removed, photo.album_placement_id] });
    else setPlacements(placements.filter(row => row !== photo).map((row, i) => ({ ...row, display_order: i + 1 })));
  }
  async function savePhotos() {
    if (!changes) return;
    const result = await run(() => live
      ? client.removeAlbumPlacements(album, changes.removed, changes.version)
      : client.setAlbumPlacements(album, changes.rows, changes.version));
    if (result) setEdits(null);
  }
  function movePhoto(index, offset) {
    const rows = [...placements];
    const [photo] = rows.splice(index, 1);
    rows.splice(index + offset, 0, photo);
    setPlacements(rows.map((row, i) => ({ ...row, display_order: i + 1 })));
  }
  function selectCover(index) {
    setPlacements(placements.map((row, i) => ({ ...row, is_cover: i === index && !row.is_cover })));
  }
  return <>
    {editor && <form onSubmit={submit(async (v)=>{const row=await uploadSelected(client,file,v.purpose,v.classification);setAsset(row.media_asset_id);})}>
      <h2>{label(interfaceLanguage,"Media library")}</h2><label>{label(interfaceLanguage,"Purpose")}<select name="purpose">{['site_media','gallery_private','announcement_files','profile'].map((p)=><option key={p} value={p}>{label(interfaceLanguage,p)}</option>)}</select></label>
      <label>{label(interfaceLanguage,"Classification")}<select name="classification"><option value="private">{label(interfaceLanguage,"private")}</option><option value="public">{label(interfaceLanguage,"public")}</option><option value="restricted">{label(interfaceLanguage,"restricted")}</option></select></label>
      <label>{label(interfaceLanguage,"File")}<input type="file" required accept="image/png,image/jpeg,application/pdf" onChange={(e)=>setFile(e.target.files[0])}/></label><button>{label(interfaceLanguage,"Upload to quarantine")}</button>
    </form>}
    <label>{label(interfaceLanguage,"Asset")}<select aria-label={label(interfaceLanguage,"Asset")} value={asset} onChange={(e)=>setAsset(e.target.value)}><option />{data.assets.map((a)=><option key={a.id} value={a.id}>{a.purpose} · {a.scan} · {a.clearance} · {a.id}</option>)}</select></label>
    {asset && mediaManager && <section><button onClick={()=>run(()=>client.recordMediaScan(asset,'unavailable'))}>{label(interfaceLanguage,"Run fixture scanner")}</button>
      <form onSubmit={submit((v)=>client.releaseMediaAsset(asset,v.basis))}><label>{label(interfaceLanguage,"Approval reference")}<input name="basis" required minLength="3" /></label><button>{label(interfaceLanguage,"Clear asset")}</button></form>
      <button onClick={()=>run(()=>client.softDeleteMediaAsset(asset))}>{label(interfaceLanguage,"Retire asset")}</button>
      <button onClick={()=>run(()=>client.cleanupMediaAsset(asset))}>{label(interfaceLanguage,"Apply authorized disposition")}</button>
    </section>}
    {editor && <section><h2>{label(interfaceLanguage,"Album")}</h2><label>{label(interfaceLanguage,"Album release")}<select value={album} onChange={(e)=>{setAlbum(e.target.value);setEdits(null);setAccess('');}}><option />{albums.map((r)=><option value={r.id} key={r.id}>{r.stage} · {r.id}</option>)}</select></label>
      {album && <>
        {live && <p>{{en:'Only removals are immediate. Publish a draft to change photos, captions, order or cover.',fr:'Seuls les retraits sont immédiats. Publiez un brouillon pour les autres modifications.',ar:'الحذف فوري. انشر مسودة لتغيير الصور أو ترتيبها أو غلافها.'}[interfaceLanguage]}</p>}
        {draft && <form onSubmit={(e)=>{e.preventDefault();const v=Object.fromEntries(new FormData(e.currentTarget));setPlacements([...placements,{media_asset_id:asset,display_order:placements.length+1,is_cover:!!v.cover,captions:{en:v.en,fr:v.fr,ar:v.ar}}]);}}>
        {['en','fr','ar'].map((l)=><label key={l}>{label(interfaceLanguage,'Caption')} ({l})<input dir={l==='ar'?'rtl':'ltr'} name={l}/></label>)}
        <label>{label(interfaceLanguage,"Cover")}<input type="checkbox" name="cover" /></label><button disabled={!asset}>{label(interfaceLanguage,"Append selected photo")}</button></form>}
        <ol>{placements.map((photo,index)=><li key={photo.album_placement_id ?? photo.display_order}>
          <span>{photo.media_asset_id}</span>
          <fieldset disabled={!draft}>{['en','fr','ar'].map(locale=><label key={locale}>{label(interfaceLanguage,"Caption")} ({locale})
            <input dir={locale==='ar'?'rtl':'ltr'} value={photo.captions?.[locale] ?? ''} maxLength={400}
              onChange={event=>setPlacements(placements.map((row,i)=>i===index
                ? {...row,captions:{...row.captions,[locale]:event.target.value}} : row))}/>
          </label>)}
          <label>{label(interfaceLanguage,"Cover")}<input type="checkbox" checked={photo.is_cover} onChange={()=>selectCover(index)}/></label>
          <button disabled={index===0} onClick={()=>movePhoto(index,-1)}>{label(interfaceLanguage,"Move up")}</button>
          <button disabled={index===placements.length-1} onClick={()=>movePhoto(index,1)}>{label(interfaceLanguage,"Move down")}</button>
          </fieldset><button disabled={!draft && !live} onClick={()=>removePhoto(photo)}>{label(interfaceLanguage,"Remove photo")}</button>
        </li>)}</ol>
        <button disabled={(!live && !draft) || !placements.length} onClick={() => live
          ? edit({ removed: visible.map(p => p.album_placement_id) })
          : setPlacements([])}>{label(interfaceLanguage,"Clear selection")}</button>
        <button disabled={!changes} onClick={savePhotos}>{label(interfaceLanguage,"Save placement order")}</button>
        <form onSubmit={submit(async(v)=>{const g=await client.grantAlbumAccess(album,{...v,starts_at:v.starts_at?new Date(v.starts_at).toISOString():null,ends_at:v.ends_at?new Date(v.ends_at).toISOString():null});setAccess(g.album_access_grant_id);})}><label>{label(interfaceLanguage,"Grantee person ID")}<input required name="person_id" /></label>
          <label>{label(interfaceLanguage,"From")}<input type="datetime-local" name="starts_at" /></label>
          <label>{label(interfaceLanguage,"Until")}<input type="datetime-local" name="ends_at" /></label>
          <label>{label(interfaceLanguage,"Authority evidence")}<input name="authority_evidence" required minLength="3" /></label><button>{label(interfaceLanguage,"Grant access")}</button></form>
        <label>{label(interfaceLanguage,"Access grant ID")}<select value={access} onChange={(e)=>setAccess(e.target.value)}><option />{grants.map(g=><option key={g.id} value={g.id}>{g.person}</option>)}</select></label><button disabled={!access} onClick={()=>run(()=>client.revokeAlbumAccess(access))}>{label(interfaceLanguage,"Revoke access")}</button></>}
    </section>
    }{consentManager && <section><h2>{label(interfaceLanguage,"Consent and takedown")}</h2><form onSubmit={submit(async(v)=>{const s=await client.upsertMediaSubject({...v,person_id:person||null});setSubject(s.media_subject_id);})}>
      <label>{label(interfaceLanguage,"Designation")}<input required name="protected_designation" /></label><label>{label(interfaceLanguage,"Person ID")}<input value={person} onChange={(e)=>setPerson(e.target.value)} /></label><button>{label(interfaceLanguage,"Register subject")}</button></form>
      <label>{label(interfaceLanguage,"Subject ID")}<select value={subject} onChange={(e)=>setSubject(e.target.value)}><option />{data.subjects.map(s=><option key={s.id} value={s.id}>{s.name}</option>)}</select></label>
      <form onSubmit={submit((v)=>client.createDepiction(asset,{media_subject_id:subject,identification_basis:v.basis}))}><label>{label(interfaceLanguage,"Identification basis")}<input required minLength="3" name="basis" /></label><button disabled={!asset||!subject}>{label(interfaceLanguage,"Record depiction")}</button></form>
      <form onSubmit={submit(async(v)=>{const g=await client.grantConsent({...v,valid_until:v.valid_until ? new Date(v.valid_until).toISOString() : null,publication_scope:v.publication_scope || null,
        media_subject_id:subject,authorized_purpose:data.assets.find(a=>a.id===asset).purpose,
        release_ids:consentRelease?[consentRelease]:[],asset_ids:consentRelease?[]:[asset]});setGrant(g.consent_grant_id);})}>
        <label>{label(interfaceLanguage,"Visibility")}<select name="publication_scope"><option value="">{label(interfaceLanguage,"Any")}</option>{['public','restricted'].map(k=><option key={k} value={k}>{label(interfaceLanguage,k)}</option>)}</select></label>
        <label>{label(interfaceLanguage,"Album release")}<select value={consentRelease} onChange={e=>setConsentRelease(e.target.value)}><option value="">{label(interfaceLanguage,"Any")}</option>{data.releases.map(r=><option key={r.id} value={r.id}>{r.stage} ? {r.id}</option>)}</select></label>
        <label>{label(interfaceLanguage,"Until")}<input type="datetime-local" name="valid_until" /></label>
        <label>{label(interfaceLanguage,"Consent evidence")}<input name="evidence_description" required minLength="3" /></label><button disabled={!subject||!asset}>{label(interfaceLanguage,"Record consent")}</button></form>
      <form onSubmit={submit((v)=>client.withdrawConsent(grant,v))}><label>{label(interfaceLanguage,"Consent grant ID")}<select value={grant} onChange={(e)=>setGrant(e.target.value)}><option />{data.consents.filter(c=>!subject || c.subject===subject).map(c=><option key={c.id} value={c.id}>{c.purpose} ? {c.id}</option>)}</select></label><label>{label(interfaceLanguage,"Visibility")}<select name="affected_scope"><option value="all">{label(interfaceLanguage,"All scopes")}</option>{['public','restricted'].map(k=><option key={k} value={k}>{label(interfaceLanguage,k)}</option>)}</select></label><label>{label(interfaceLanguage,"Withdrawal evidence")}<input name="evidence_description" required minLength="3" /></label><button disabled={!grant}>{label(interfaceLanguage,"Withdraw consent")}</button></form>
      <button onClick={()=>run(async()=>setReviews(await client.listPublicationReviews('pending')))}>{label(interfaceLanguage,"Load pending reviews")}</button>
      {reviews?.length===0 && <p>{label(interfaceLanguage,"No pending reviews")}</p>}
      {reviews?.map(r=><form aria-label={reviewTitle(r)} key={r.publication_review_id} onSubmit={submit(async(v)=>{await client.resolvePublicationReview(r.publication_review_id,{...v,replacement_asset_id:v.replacement_asset_id||null});setReviews(await client.listPublicationReviews('pending'));})}>
        <h3>{reviewTitle(r)}</h3>
        <dl>
          <dt>{reviewCopy[4]}</dt><dd>{r.publication_review_id}</dd>
          {r.parent_visible && <>
            {r.content_release_id && <><dt>{reviewCopy[0]}</dt><dd>{r.content_release_id}</dd></>}
            <dt>{reviewCopy[1]}</dt><dd>{r.parent_use_id}</dd>
            <dt>{reviewCopy[2]}</dt><dd>{r.reviewed_asset_id}</dd>
          </>}
        </dl>
        <label>{label(interfaceLanguage,"Decision")}<select name="disposition"><option value="removed">{label(interfaceLanguage,"removed")}</option>{r.parent_visible && ['album','embed'].includes(r.affected_use) &&
            <option value="replaced">{label(interfaceLanguage,"replaced")}</option>}<option value="retained_with_basis">{label(interfaceLanguage,"retained_with_basis")}</option></select></label>
        {r.parent_visible && ['album','embed'].includes(r.affected_use) &&
          <label>{label(interfaceLanguage,"Replacement asset")}<input name="replacement_asset_id" /></label>}<label>{label(interfaceLanguage,"Residual exposure")}<input name="residual_exposure" required /></label><label><input type="checkbox" required />{reviewCopy[5]} · {reviewTitle(r)}</label>
        <button>{label(interfaceLanguage,"Apply decision")}</button></form>)}
    </section>}
  </>;
}
