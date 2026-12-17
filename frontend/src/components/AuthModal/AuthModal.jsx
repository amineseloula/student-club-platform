import { useEffect, useState } from 'react';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import AuthForm from '../../pages/Auth/AuthForm';
import { navigate } from '../../router/hashRouter';
import styles from './AuthModal.module.css';

export default function AuthModal({ isOpen, initialTab = 'login', subtitle, onClose, onSuccess }) {
  const [tab, setTab] = useState(initialTab === 'register' ? 'signup' : 'login');
  const { t } = useIdentityCopy();

  useEffect(() => {
    if (!isOpen) return undefined;
    const handleKey = (event) => {
      if (event.key === 'Escape') onClose();
    };
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    window.addEventListener('keydown', handleKey);
    return () => {
      document.body.style.overflow = previousOverflow;
      window.removeEventListener('keydown', handleKey);
    };
  }, [isOpen, onClose]);

  if (!isOpen) return null;

  return <div className={styles.backdrop} role="dialog" aria-modal="true" aria-labelledby="auth-modal-title" onClick={onClose}>
    <div className={styles.card} onClick={(event) => event.stopPropagation()}>
      <button type="button" className={styles.closeBtn} onClick={onClose} aria-label={t.close}>×</button>
      <div className={styles.tabs} role="tablist" aria-label={t.account}>
        {['login', 'signup'].map((mode) => <button key={mode} type="button" role="tab" aria-selected={tab === mode}
          className={`${styles.tab} ${tab === mode ? styles.tabActive : ''}`} onClick={() => setTab(mode)}>{t[mode]}</button>)}
      </div>
      <h2 id="auth-modal-title" className={styles.title}>{t[tab]}</h2>
      {subtitle && <p className={styles.subtitle}>{subtitle}</p>}
      <AuthForm key={tab} mode={tab} onNavigate={onClose} onSignedIn={(user) => {
        if (onSuccess) onSuccess(user);
        else navigate('/membre/profil');
        onClose();
      }} />
    </div>
  </div>;
}
