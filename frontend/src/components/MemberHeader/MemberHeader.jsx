import { useAuth } from '../../context/useAuth';
import LanguageSwitcher from '../LanguageSwitcher/LanguageSwitcher';
import { useCommsCopy } from '../../pages/Communications/communicationCopy';
import { useNotificationCount } from '../../pages/Communications/communicationState';
import styles from './MemberHeader.module.css';

export default function MemberHeader({
  breadcrumbTitle = 'Tableau de bord',
  onOpenMobile,
  roleBadge = 'Membre',
  roleBadgeTone = 'success', // 'success' (green) or 'info' (blue)
  userRole = 'Membre',
  userName,
}) {
  const { user } = useAuth();
  const { t } = useCommsCopy();
  const unreadCount = useNotificationCount();
  const displayName = userName || user?.name || 'LDC';

  return (
    <header className={styles.header}>
      <div className={styles.leftContainer}>
        <button
          type="button"
          className={styles.mobileMenuBtn}
          onClick={onOpenMobile}
          aria-label="Ouvrir le menu"
        >
          ☰
        </button>

        <nav className={styles.breadcrumb} aria-label="Fil d'Ariane">
          <a href="#/membre" className={styles.breadcrumbPrefix}>
            LDC
          </a>
          <span className={styles.breadcrumbSeparator}>/</span>
          <span className={styles.breadcrumbCurrent}>{breadcrumbTitle}</span>
        </nav>
      </div>

      <div className={styles.rightContainer}>
        <span
          className={`${styles.memberBadge} ${roleBadgeTone === 'info' ? styles.memberBadgeInfo : ''}`}
        >
          {roleBadge}
        </span>

        <LanguageSwitcher />

        <div className={styles.notificationWrapper}>
          <a
            href="#/membre/notifications"
            className={styles.notificationBtn}
            aria-label={unreadCount === null ? t('notifications') : `${t('notifications')} (${unreadCount})`}
          >
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9" />
              <path d="M13.73 21a2 2 0 0 1-3.46 0" />
            </svg>
          </a>
          {unreadCount > 0 && <span className={styles.notificationBadge} aria-hidden="true">{unreadCount > 99 ? '99+' : unreadCount}</span>}
        </div>

        <a
          href="#/membre/profil"
          className={styles.profileBtn}
        >
          <div className={styles.avatar} aria-hidden="true">{displayName.slice(0, 2).toUpperCase()}</div>
          <div className={styles.userInfo}>
            <span className={styles.userName}>{displayName}</span>
            <span className={styles.userRole}>{userRole}</span>
          </div>
          <span className={styles.chevron}>›</span>
        </a>
      </div>
    </header>
  );
}
