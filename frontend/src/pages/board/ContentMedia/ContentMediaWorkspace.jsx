import { useMemo, useState } from 'react';
import { useAuth } from '../../../context/useAuth';
import { createContentApi, directionForLanguage } from '../../../services/contentApi';

export default function ContentMediaWorkspace() {
  const { session } = useAuth();
  const contentApi = useMemo(
    () =>
      createContentApi({
        getToken: async () => session?.access_token || null,
      }),
    [session],
  );

  const [tab, setTab] = useState('cms');
  const [statusMessage, setStatusMessage] = useState('');
  const [errorMessage, setErrorMessage] = useState('');

  // CMS state
  const [slug, setSlug] = useState('home-hero');
  const [contentKind, setContentKind] = useState('section');
  const [itemId, setItemId] = useState('');
  const [language, setLanguage] = useState('fr');
  const [title, setTitle] = useState('');
  const [summary, setSummary] = useState('');
  const [body, setBody] = useState('');
  const [revisionId, setRevisionId] = useState('');
  const [releaseId, setReleaseId] = useState('');
  const [preview, setPreview] = useState(null);

  // Media & Consent state
  const [assetId, setAssetId] = useState('');
  const [consentGrantId, setConsentGrantId] = useState('');
  const [reviewId, setReviewId] = useState('');

  const runAction = async (label, fn) => {
    setErrorMessage('');
    setStatusMessage('');
    try {
      const result = await fn();
      setStatusMessage(`${label}: ${JSON.stringify(result)}`);
      return result;
    } catch (err) {
      setErrorMessage(err.message || err.code || 'Operation failed');
      return null;
    }
  };

  return (
    <div style={{ padding: '1.5rem', maxWidth: 960, margin: '0 auto' }}>
      <header style={{ marginBottom: '1.25rem' }}>
        <h1>CMS, Galeries, Médias Privés &amp; Consentement</h1>
        <p style={{ color: '#4b5563' }}>
          Gestion éditoriale multilingue (EN / FR / AR RTL), publications planifiées, quarantaine média et retraits de consentement.
        </p>
      </header>

      <nav style={{ display: 'flex', gap: '0.5rem', marginBottom: '1.25rem' }}>
        <button type="button" onClick={() => setTab('cms')} aria-pressed={tab === 'cms'}>
          CMS &amp; Publications
        </button>
        <button type="button" onClick={() => setTab('media')} aria-pressed={tab === 'media'}>
          Médias &amp; Consentement
        </button>
      </nav>

      {statusMessage && (
        <p role="status" style={{ padding: '0.75rem', background: '#ecfdf5', color: '#065f46', borderRadius: 8 }}>
          {statusMessage}
        </p>
      )}
      {errorMessage && (
        <p role="alert" style={{ padding: '0.75rem', background: '#fef2f2', color: '#991b1b', borderRadius: 8 }}>
          {errorMessage}
        </p>
      )}

      {tab === 'cms' && (
        <section style={{ display: 'grid', gap: '1rem' }}>
          <div style={{ display: 'grid', gap: '0.5rem', padding: '1rem', border: '1px solid #e5e7eb', borderRadius: 8 }}>
            <h2>1. Élément de contenu &amp; Révision localisée</h2>
            <label>
              Slug
              <input value={slug} onChange={(e) => setSlug(e.target.value)} />
            </label>
            <label>
              Type
              <select value={contentKind} onChange={(e) => setContentKind(e.target.value)}>
                <option value="section">Section</option>
                <option value="article">Article</option>
                <option value="news">Actualité</option>
                <option value="faq">FAQ</option>
                <option value="album">Album</option>
                <option value="partner_presentation">Partenaire</option>
              </select>
            </label>
            <button
              type="button"
              onClick={() =>
                runAction('Item enregistré', async () => {
                  const res = await contentApi.upsertContentItem({ content_kind: contentKind, slug });
                  setItemId(res.content_item_id);
                  return res;
                })
              }
            >
              Créer / Mettre à jour l&apos;élément
            </button>

            <label>
              ID élément
              <input value={itemId} onChange={(e) => setItemId(e.target.value)} placeholder="UUID" />
            </label>
            <label>
              Langue de la révision
              <select value={language} onChange={(e) => setLanguage(e.target.value)}>
                <option value="en">English (LTR)</option>
                <option value="fr">Français (LTR)</option>
                <option value="ar">العربية (RTL)</option>
              </select>
            </label>
            <label>
              Titre
              <input
                dir={directionForLanguage(language)}
                value={title}
                onChange={(e) => setTitle(e.target.value)}
              />
            </label>
            <label>
              Résumé
              <input
                dir={directionForLanguage(language)}
                value={summary}
                onChange={(e) => setSummary(e.target.value)}
              />
            </label>
            <label>
              Contenu
              <textarea
                dir={directionForLanguage(language)}
                rows={4}
                value={body}
                onChange={(e) => setBody(e.target.value)}
              />
            </label>
            <button
              type="button"
              disabled={!itemId || !title}
              onClick={() =>
                runAction('Révision enregistrée', async () => {
                  const res = await contentApi.addRevision(itemId, {
                    language,
                    title,
                    summary: summary || null,
                    body: body || null,
                  });
                  setRevisionId(res.content_revision_id);
                  return res;
                })
              }
            >
              Enregistrer une révision ({language.toUpperCase()})
            </button>
          </div>

          <div style={{ display: 'grid', gap: '0.5rem', padding: '1rem', border: '1px solid #e5e7eb', borderRadius: 8 }}>
            <h2>2. Release &amp; Publication</h2>
            <label>
              ID révision épinglée
              <input value={revisionId} onChange={(e) => setRevisionId(e.target.value)} placeholder="UUID" />
            </label>
            <div style={{ display: 'flex', gap: '0.5rem', flexWrap: 'wrap' }}>
              <button
                type="button"
                disabled={!itemId || !revisionId}
                onClick={() =>
                  runAction('Release créée', async () => {
                    const res = await contentApi.createRelease(itemId, { revision_ids: [revisionId] });
                    setReleaseId(res.content_release_id);
                    return res;
                  })
                }
              >
                Créer un brouillon de release
              </button>
              <button
                type="button"
                disabled={!releaseId}
                onClick={() => runAction('Release publiée', () => contentApi.publishRelease(releaseId))}
              >
                Publier la release
              </button>
              <button
                type="button"
                disabled={!releaseId}
                onClick={() => runAction('Release archivée', () => contentApi.archiveRelease(releaseId))}
              >
                Archiver
              </button>
              <button
                type="button"
                onClick={() =>
                  runAction('Aperçu public', async () => {
                    const res = await contentApi.getPublicContent(slug, language);
                    setPreview(res);
                    return res;
                  })
                }
              >
                Charger l&apos;aperçu public ({language})
              </button>
            </div>
            {preview && (
              <article
                dir={preview.direction}
                style={{ padding: '0.75rem', background: '#f9fafb', borderRadius: 6 }}
              >
                <small>
                  Langue retournée : {preview.language} ({preview.direction})
                </small>
                <h3>{preview.title}</h3>
                {preview.summary && <p>{preview.summary}</p>}
              </article>
            )}
          </div>
        </section>
      )}

      {tab === 'media' && (
        <section style={{ display: 'grid', gap: '1rem' }}>
          <div style={{ display: 'grid', gap: '0.5rem', padding: '1rem', border: '1px solid #e5e7eb', borderRadius: 8 }}>
            <h2>Quarantaine, Scan &amp; Libération</h2>
            <label>
              ID Asset Média
              <input value={assetId} onChange={(e) => setAssetId(e.target.value)} placeholder="UUID" />
            </label>
            <div style={{ display: 'flex', gap: '0.5rem', flexWrap: 'wrap' }}>
              <button
                type="button"
                disabled={!assetId}
                onClick={() => runAction('Scan validé', () => contentApi.recordMediaScan(assetId, 'clean'))}
              >
                Marquer scan propre
              </button>
              <button
                type="button"
                disabled={!assetId}
                onClick={() =>
                  runAction('Asset libéré', () => contentApi.releaseMediaAsset(assetId, 'board-approval'))
                }
              >
                Libérer de quarantaine
              </button>
              <button
                type="button"
                disabled={!assetId}
                onClick={() => runAction('Suppression logique', () => contentApi.softDeleteMediaAsset(assetId))}
              >
                Suppression logique
              </button>
            </div>
          </div>

          <div style={{ display: 'grid', gap: '0.5rem', padding: '1rem', border: '1px solid #e5e7eb', borderRadius: 8 }}>
            <h2>Retrait de consentement &amp; Revue de publication</h2>
            <label>
              ID Consent Grant
              <input value={consentGrantId} onChange={(e) => setConsentGrantId(e.target.value)} placeholder="UUID" />
            </label>
            <button
              type="button"
              disabled={!consentGrantId}
              onClick={() =>
                runAction('Consentement retiré', () =>
                  contentApi.withdrawConsent(consentGrantId, {
                    affected_scope: 'all',
                    evidence_description: 'Retrait demandé via tableau de bord',
                  }),
                )
              }
            >
              Enregistrer le retrait
            </button>
            <label>
              ID Publication Review
              <input value={reviewId} onChange={(e) => setReviewId(e.target.value)} placeholder="UUID" />
            </label>
            <button
              type="button"
              disabled={!reviewId}
              onClick={() =>
                runAction('Revue résolue (retrait)', () =>
                  contentApi.resolvePublicationReview(reviewId, {
                    disposition: 'removed',
                    residual_exposure: 'none',
                  }),
                )
              }
            >
              Résoudre (Retiré)
            </button>
          </div>
        </section>
      )}
    </div>
  );
}
