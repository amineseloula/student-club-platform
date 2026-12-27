import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { createContentApi } from '../../services/contentApi';
import styles from './News/NewsListPage.module.css';
import gallery from './Gallery/GalleryPage.module.css';
import detail from './NewsDetail/NewsDetailPage.module.css';
import GalleryLightbox from '../../components/GalleryLightbox/GalleryLightbox';

function Media({ client, release, asset, signed, caption, className, documentLabel }) {
  const [image,setImage]=useState(null);
  const src=image?.asset===asset && image.release===release && image.client===client && image.signed===signed ? image.url : '';
  useEffect(()=>{
    const ctrl=new AbortController(); let url;

    client.releaseMedia(release,asset,signed,ctrl.signal).then(blob=>{
      if (!ctrl.signal.aborted) {url=URL.createObjectURL(blob);setImage({asset,release,client,signed,url});}
    }).catch(()=>{});
    return ()=>{ctrl.abort();if(url)URL.revokeObjectURL(url);};
  },[client,release,asset,signed]);
  if (!src) return null;
  if (documentLabel) return <a href={src} download>{caption || documentLabel}</a>;
  const imageElement = <img src={src} alt={caption || ''} className={className} style={{maxWidth:'100%'}} />;
  return className ? imageElement : <figure>{imageElement}{caption && <figcaption>{caption}</figcaption>}</figure>;
}

function AlbumPhotos({result, language, client, signed}) {
  const [index, setIndex] = useState(null);
  const copy = {en:['All albums','Slideshow','Photo'],fr:['Tous les albums','Diaporama','Photo'],ar:['كل الألبومات','عرض الشرائح','صورة']}[language];
  const photos = result.items.map(photo => {
    const actual = [language, 'en', 'fr', 'ar'].find(locale=>photo.captions?.[locale]);
    return {...photo, caption:photo.captions?.[actual] || photo.caption, language:actual, direction:actual ? (actual==='ar'?'rtl':'ltr') : 'auto'};
  });
  const image = (photo,className) => <Media client={client} release={result.content_release_id} asset={photo.media_asset_id}
    signed={signed} caption={photo.caption} className={className} />;
  return <div className={gallery.albumView}>
    <div className={gallery.albumHeader}>
      <div><a className={gallery.backToAlbums} href="#/galerie">{copy[0]}</a>
        <h2 className={gallery.selectedTitle} lang={result.language} dir={result.direction}>{result.title}</h2></div>
      {photos.length>0 && <button className={gallery.slideshowBtn} onClick={()=>setIndex(0)}>{copy[1]}</button>}
    </div>
    <div className={gallery.photosGrid}>{photos.map((photo,i)=>
      <button key={photo.album_placement_id} className={gallery.photoCard} onClick={()=>setIndex(i)} aria-label={photo.caption || copy[2]}>
        <div className={gallery.photoImgWrap}>{image(photo,gallery.photoImg)}</div>
        {photo.caption && <div className={gallery.photoInfo} lang={photo.language} dir={photo.direction}>{photo.caption}</div>}
      </button>)}</div>
    <GalleryLightbox items={photos} activeIndex={index} onSelect={setIndex} onClose={()=>setIndex(null)} renderImage={image} language={language}/>
  </div>;
}

export default function ManagedContent({kind='journal',slug,section,album,compact=false}) {
  const { api,user }=useAuth();
  const { language }=useIdentityCopy();
  const client=useMemo(()=>createContentApi({transport:api.content}),[api]);
  const [response,setResponse]=useState(null);
  const [retry,setRetry]=useState(0);
  const signed=Boolean(user);
  const queryKey=JSON.stringify([kind,slug,album,language,user?.id,retry]);
  const current=response?.key===queryKey && response.client===client ? response : null;
  const result=current?.value;
  const error=current?.error;
  const copy=({en:['News','Gallery','Loading…','No publications yet.','Retry'],fr:['Actualités','Galerie','Chargement…','Aucune publication.','Réessayer'],ar:['الأخبار','المعرض','جار التحميل…','لا توجد منشورات.','إعادة المحاولة']})[language] || [];
  useEffect(()=>{
    const ctrl=new AbortController();
    function load() {
      if (album) return client.getAlbum(album, ctrl.signal, signed, language);
      if (slug) return client.getPublicContent(slug, language, ctrl.signal);
      if (kind === 'partner_presentation') {
        return client.getPublicPartners(ctrl.signal, language).then(partners =>
          partners.map(({profile, sponsorships}) => ({...profile, sponsored: sponsorships.length > 0})));
      }
      if (kind === 'album' && signed) return client.myAlbums(language, ctrl.signal);
      return client.catalog(kind, language, ctrl.signal);
    }
    const query = load();
    query.then(value=>{if(!ctrl.signal.aborted)setResponse({key:queryKey,client,value});}).catch(failure=>{if(!ctrl.signal.aborted)setResponse({key:queryKey,client,error:failure.code||failure.message});});
    return ()=>ctrl.abort();
  },[client,kind,slug,language,album,signed,queryKey]);
  const rows=slug?(result?[result]:[]):Array.isArray(result)?result.filter(r=>!section||r.section_purpose===section):[];
  if(compact && !error && !rows.length)return null;
  return <section className={styles.page}>
    {!compact && !slug && <header className={styles.hero}><div className={styles.container}><h1 className={styles.heroTitle}>{kind==='album'?copy[1]:copy[0]}</h1></div></header>}
    <div className={slug ? detail.articleContainer : styles.container}>
      {error && <p role="alert">{error} <button onClick={()=>setRetry(n=>n+1)}>{copy[4]}</button></p>}
      {!result&&!error&&<p role="status">{copy[2]}</p>}
      {result && !album && !rows.length && <p>{copy[3]}</p>}
      {kind==='album' && !album && <div className={gallery.albumGrid}>{rows.map(r=><article className={gallery.albumCard} key={r.release_id} lang={r.language} dir={r.direction}>
        <a className={gallery.albumBtn} href={'#/galerie/'+encodeURIComponent(r.release_id)}>
          {r.cover_asset_id && <Media client={client} release={r.release_id} asset={r.cover_asset_id} signed={signed} className={gallery.albumImg}/>}
          <div className={gallery.albumOverlay}/><div className={gallery.albumContent}><h2 className={gallery.albumTitle}>{r.title}</h2>
            {r.summary && <p className={gallery.albumDesc}>{r.summary}</p>}</div>
        </a></article>)}</div>}
      {slug && <a href="#/actualites" className={detail.backLink}>{copy[0]}</a>}
      {kind!=='album' && <div className={kind==='journal' && !slug ? styles.newsGrid : undefined}>{rows.map(r=><article lang={r.language} dir={r.direction} key={r.release_id} className={slug ? detail.body : styles.card}>
        <div className={slug ? detail.sectionBlock : styles.cardBody}>
          {r.featured && <span className={styles.featuredTag}>{{en:'Featured',fr:'À la une',ar:'مميز'}[r.language]}</span>}
          {slug ? <h1 className={detail.title}>{r.title}</h1> : <h2 className={styles.cardTitle}>{compact && kind!=='journal'?r.title:<a href={'#/actualites/'+encodeURIComponent(r.slug)}>{r.title}</a>}</h2>}
          {r.summary&&<p>{r.summary}</p>}{(slug||compact)&&<p style={{whiteSpace:'pre-line'}}>{r.body}</p>}
          {r.sponsored && <p>{{en:'Sponsor',fr:'Commanditaire',ar:'جهة راعية'}[r.language]}</p>}
          {(r.embeds||[]).map(a=><Media key={a.media_asset_id} client={client} release={r.release_id} asset={a.media_asset_id} signed={false}
            documentLabel={a.mime_type==='application/pdf' ? 'PDF' : null} caption={r.display_caption}/>)}
          {slug&&r.related_articles?.map(a=><a key={a.slug} href={'#/actualites/'+encodeURIComponent(a.slug)}>{a.slug}</a>)}
        </div></article>)}</div>}
      {album && result && <AlbumPhotos key={queryKey} result={result} language={language} client={client} signed={signed}/>}
      {album && result?.items?.length===0 && <p>{copy[3]}</p>}
    </div>
  </section>;
}
