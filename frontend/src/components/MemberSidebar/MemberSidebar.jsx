import { useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { contentScopes } from '../../services/contentApi';
import { hasScope } from '../../pages/Identity/workspaceHooks';
import { workspaceCopy } from '../../pages/Identity/workspaceCopy';
import Icon from '../Icon/Icon';
import styles from './MemberSidebar.module.css';
import ldcLogo from '../../assets/member/ldc-logo.png';

const MEMBER_NAV_ITEMS = [
  {
    id: 'dashboard',
    label: 'Tableau de bord',
    href: '#/membre',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <path d="m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z" />
        <polyline points="9 22 9 12 15 12 15 22" />
      </svg>
    )
  },
  {
    id: 'events',
    label: 'Mes événements',
    href: '#/membre/evenements',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <rect x="3" y="4" width="18" height="18" rx="2" ry="2" />
        <line x1="16" y1="2" x2="16" y2="6" />
        <line x1="8" y1="2" x2="8" y2="6" />
        <line x1="3" y1="10" x2="21" y2="10" />
      </svg>
    )
  },
  {
    id: 'announcements',
    label: 'Annonces',
    href: '#/membre/annonces',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <path d="m3 11 18-5v12L3 13v-2z" />
        <path d="M11.6 16.8a3 3 0 1 1-5.8-1.6" />
      </svg>
    )
  },
  {
    id: 'notifications',
    label: 'Notifications',
    badge: '4',
    href: '#/membre/notifications',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9" />
        <path d="M13.73 21a2 2 0 0 1-3.46 0" />
      </svg>
    )
  },
  {
    id: 'profile',
    label: 'Mon profil',
    href: '#/membre/profil',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2" />
        <circle cx="12" cy="7" r="4" />
      </svg>
    )
  },
  {
    id: 'settings',
    label: 'Paramètres',
    href: '#/membre/parametres',
    icon: (
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
        <circle cx="12" cy="12" r="3" />
        <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1 0 2.83 2 2 0 0 1-2.83 0l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-2 2 2 2 0 0 1-2-2v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83 0 2 2 0 0 1 0-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1-2-2 2 2 0 0 1 2-2h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 0-2.83 2 2 0 0 1 2.83 0l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 2-2 2 2 0 0 1 2 2v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 0 2 2 0 0 1 0 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-.09a1.65 1.65 0 0 0-1.51 1z" />
      </svg>
    )
  }
];

export default function MemberSidebar({
  activePage,
  isMobileOpen,
  onCloseMobile,
  navItems,
  sectionTitle = 'Espace Membre',
  statusCard,
  memberSpaceLabel = 'Mon espace membre',
  logoutLabel,
}) {
  const { logout, account } = useAuth();
  const { t, message, language } = useIdentityCopy();
  const copy = workspaceCopy(language);
  const items = navItems || [...MEMBER_NAV_ITEMS,
    { id: 'membership', label: copy.membership, href: '#/membre/adhesion', icon: <Icon name="file" /> },
    { id: 'governance', label: copy.governance, href: '#/membre/gouvernance', icon: <Icon name="users" /> },
    { id: 'account', label: copy.privacy, href: '#/membre/compte', icon: <Icon name="lock" /> },
  ];
  if (!navItems && contentScopes.some(scope => hasScope(account,scope))) {
    items.push({ id:'content',label: {en:'Content and media',fr:'Contenu et m\u00e9dias',ar:'\u0627\u0644\u0645\u062d\u062a\u0648\u0649 \u0648\u0627\u0644\u0648\u0633\u0627\u0626\u0637'}[language],
      href:'#/bureau/contenu-media',icon:<Icon name="pencil" /> });
  }
  const standing = statusCard || { title: t.member, status: account?.active_membership ? t.memberActive : t.memberInactive };
  const [error, setError] = useState('');

  async function signOut() {
    try { await logout(); } catch (failure) { setError(failure.code || 'unavailable'); }
  }

  return (
    <aside className={`${styles.sidebar} ${isMobileOpen ? styles.sidebarOpen : ''}`}>
      <div>
        <div className={styles.brandHeader}>
          <a href="#/membre" className={styles.logoLink} aria-label="Accueil LDC">
            <img
              src={ldcLogo}
              alt="LDC by ESTIN"
              className={styles.logoImage}
            />
          </a>
          <button
            type="button"
            className={styles.closeMobileBtn}
            onClick={onCloseMobile}
            aria-label="Fermer le menu"
          >
            ✕
          </button>
        </div>

        <div className={styles.sectionTitle}>{sectionTitle}</div>

        <ul className={styles.navList}>
          {items.map((item) => {
            const isActive = activePage === item.id;
            return (
              <li key={item.id} className={styles.navItem}>
                <a
                  href={item.href ?? '#'}
                  className={`${styles.navLink} ${isActive ? styles.navLinkActive : ''}`}
                  aria-current={isActive ? 'page' : undefined}
                >
                  {isActive && <span className={styles.activeIndicator} />}
                  <span className={styles.navIcon}>{item.icon}</span>
                  <span className={styles.navLabel}>{item.id === 'settings' ? t.settings : item.id === 'profile' ? t.profile : item.label}</span>
                  {item.badge && <span className={styles.badgeCircle}>{item.badge}</span>}
                </a>
              </li>
            );
          })}
        </ul>
      </div>

      <div className={styles.bottomSection}>
        <div className={styles.membershipCard}>
          <div className={styles.membershipTitle}>{standing.title}</div>
          <div className={styles.membershipStatus}>{standing.status}</div>
          {typeof standing.progress === 'number' && <div className={styles.progressBarTrack}>
            <div
              className={styles.progressBarFill}
              style={{ width: `${standing.progress}%` }}
            />
          </div>}
        </div>

        <div className={styles.secondaryNav}>
          <a href={account?.active_membership ? '#/membre' : '#/membre/profil'} className={styles.secondaryLink}>
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2" />
              <circle cx="12" cy="7" r="4" />
            </svg>
            <span>{memberSpaceLabel}</span>
          </a>

          <button type="button" onClick={signOut} className={styles.secondaryLink}>
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4" />
              <polyline points="16 17 21 12 16 7" />
              <line x1="21" y1="12" x2="9" y2="12" />
            </svg>
            <span>{logoutLabel || t.logout}</span>
          </button>
          {error && <p className={styles.membershipStatus} role="alert">{message(error)}</p>}
        </div>
      </div>
    </aside>
  );
}
