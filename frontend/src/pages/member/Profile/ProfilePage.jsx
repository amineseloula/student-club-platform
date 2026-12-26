import { useEffect, useMemo, useState } from 'react';
import MemberLayout from '../../../components/MemberLayout/MemberLayout';
import { useAuth } from '../../../context/useAuth';
import { useIdentityCopy } from '../../../context/useIdentityCopy';
import { createContentApi } from '../../../services/contentApi';
import { workspaceCopy } from '../../Identity/workspaceCopy';
import styles from './ProfilePage.module.css';

export default function ProfilePage() {
  const { api, account, session, user, reload } = useAuth();
  const contentApi = useMemo(
    () => createContentApi({ getToken: async () => session?.access_token || null }),
    [session],
  );
  const { t, message, language } = useIdentityCopy();
  const copy = workspaceCopy(language);
  const [profile, setProfile] = useState(null);
  const [profileImage, setProfileImage] = useState(null);
  const [imageAssetInput, setImageAssetInput] = useState('');
  const [imageStatus, setImageStatus] = useState('');
  const [editing, setEditing] = useState(false);
  const [busy, setBusy] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState('');
  const [retry, setRetry] = useState(0);

  useEffect(() => {
    const controller = new AbortController();
    void reload();
    void api.profile(controller.signal).then(setProfile, (failure) => {
      if (failure.name !== 'AbortError') setError(failure.code || 'unavailable');
      if (failure.status === 401 || failure.status === 403) void reload();
    });
    void contentApi.getMyProfileImage(controller.signal).then(
      (assignment) => setProfileImage(assignment),
      () => {},
    );
    return () => controller.abort();
  }, [api, contentApi, reload, retry]);

  async function save(event) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    setBusy(true);
    setError('');
    setSaved(false);
    try {
      setProfile(await api.updateProfile({
        expected_revision: profile.revision,
        preferred_name: form.get('preferred_name').trim() || null,
        biography: form.get('biography').trim() || null,
        profile_contact: form.get('profile_contact').trim() || null,
      }));
      setSaved(true);
      setEditing(false);
    } catch (failure) {
      setError(failure.code || 'unavailable');
      if (failure.status === 401 || failure.status === 403) void reload();
    } finally {
      setBusy(false);
    }
  }

  function reloadProfile() {
    setError('');
    setEditing(false);
    setRetry((attempt) => attempt + 1);
  }

  const title = profile?.preferred_name || user.email;
  const membership = account.active_membership ? t.memberActive : t.memberInactive;
  const sidebarProps = { statusCard: { title: t.member, status: membership } };
  const headerProps = { roleBadge: t.account, userRole: t.account, userName: title };

  return <MemberLayout activePage="profile" breadcrumbTitle={t.profile} sidebarProps={sidebarProps} headerProps={headerProps}>
    <div className={styles.container}>
      <header className={styles.headerSection}><h1 className={styles.pageTitle}>{t.profile}</h1></header>
      {error && <p role="alert">{message(error)} <button type="button" onClick={reloadProfile}>{t.retry}</button></p>}
      {!profile && !error && <p role="status">{t.busy}</p>}
      {profile && <div className={styles.profileGrid}>
        <section className={styles.profileCard}>
          <div className={styles.cover} />
          <div className={styles.identity}>
            <div className={styles.avatar} aria-hidden="true">{title.slice(0, 2).toUpperCase()}</div>
            <div><h2>{title}</h2><p>{t.emailVerified}</p></div>
            <button type="button" className={styles.editButton} onClick={() => { setEditing(!editing); setSaved(false); }}>
              {editing ? t.cancel : t.edit}
            </button>
          </div>
          {editing ? <form className={styles.form} onSubmit={save}>
            <label>{t.name}<input name="preferred_name" defaultValue={profile.preferred_name || ''} maxLength={120} /></label>
            <label>{t.biography}<textarea name="biography" defaultValue={profile.biography || ''} maxLength={2000} rows={3} /></label>
            <label>{t.contact}<input name="profile_contact" defaultValue={profile.profile_contact || ''} maxLength={254} /></label>
            <button type="submit" className={styles.primaryButton} disabled={busy}>{busy ? t.busy : t.save}</button>
          </form> : <div className={styles.details}>
            <div><span>{t.email}</span><strong dir="ltr">{user.email}</strong></div>
            {profile.profile_contact && <div><span>{t.contact}</span><strong>{profile.profile_contact}</strong></div>}
            {profile.biography && <div><span>{t.biography}</span><strong>{profile.biography}</strong></div>}
          </div>}
        </section>
        <aside className={styles.sideColumn}>
          <div className={styles.statCard}>
            <h2>{t.student}</h2><p>{account.student_verified ? t.verified : t.unverified}</p>
            <a href="#/membre/verification">{account.student_verified ? t.correction : t.student}</a>
            {account.permissions.some(({ permission }) => permission === 'identity.verification.review') || account.review_mfa_required
              ? <a href="#/bureau/verifications">{t.review}</a> : null}
          </div>
          <div className={styles.statCard}><h2>{t.member}</h2><p>{membership}</p><a href="#/membre/adhesion">{copy.membership}</a></div>
          <div className={styles.statCard}><a href="#/membre/compte">{copy.privacy}</a></div>
          <div className={styles.statCard}>
            <h2>Photo de profil</h2>
            <p>{profileImage ? `Asset: ${profileImage.media_asset_id}` : 'Aucune photo assignée'}</p>
            <form
              onSubmit={async (e) => {
                e.preventDefault();
                setImageStatus('');
                try {
                  const next = await contentApi.setMyProfileImage({
                    media_asset_id: imageAssetInput.trim(),
                    expected_assignment_id: profileImage?.profile_image_assignment_id || null,
                    visibility: 'members',
                  });
                  setProfileImage(next);
                  setImageAssetInput('');
                  setImageStatus('Photo mise à jour');
                } catch (err) {
                  setImageStatus(err.message || err.code || 'Erreur');
                }
              }}
            >
              <input
                value={imageAssetInput}
                onChange={(e) => setImageAssetInput(e.target.value)}
                placeholder="UUID asset (purpose: profile)"
              />
              <button type="submit" disabled={!imageAssetInput.trim()}>Mettre à jour</button>
            </form>
            {imageStatus && <small>{imageStatus}</small>}
          </div>
          {account.active_membership && <div className={styles.statCard}><a href="#/membre/parametres">{t.interfaceLanguage}</a></div>}
        </aside>
      </div>}
      {saved && <div className={styles.toast} role="status">{t.saved}</div>}
    </div>
  </MemberLayout>;
}
