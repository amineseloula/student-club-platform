import { useEffect, useState } from 'react';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import LanguageSwitcher from '../LanguageSwitcher/LanguageSwitcher';
import styles from './Navbar.module.css';
import clubLogo from '../../assets/logo.jpg';

const NAV_LINKS = [
  { id: 'accueil', href: '#/', match: (p) => p === '' || p === '/' || p === '/accueil' },
  { id: 'a-propos', href: '#/a-propos', match: (p) => p === '/a-propos' },
  { id: 'evenements', href: '#/evenements', match: (p) => p.startsWith('/evenements') },
  { id: 'actualites', href: '#/actualites', match: (p) => p.startsWith('/actualites') },
  { id: 'annonces', href: '#/annonces', match: (p) => p.startsWith('/annonces') },
  { id: 'galerie', href: '#/galerie', match: (p) => p === '/galerie' },
  { id: 'contact', href: '#/contact', match: (p) => p === '/contact' },
];

const navCopy = {
  en: { accueil: 'Home', 'a-propos': 'About', evenements: 'Events', actualites: 'News', annonces: 'Announcements', galerie: 'Gallery', contact: 'Contact',
    board: 'Board space', join: 'Join the club', subtitle: 'Student Club · ESTIN', nav: 'Main navigation', mobile: 'Mobile navigation', open: 'Open menu', close: 'Close menu' },
  fr: { accueil: 'Accueil', 'a-propos': 'À propos', evenements: 'Événements', actualites: 'Actualités', annonces: 'Annonces', galerie: 'Galerie', contact: 'Contact',
    board: 'Espace bureau', join: 'Rejoindre le club', subtitle: 'Club étudiant · ESTIN', nav: 'Navigation principale', mobile: 'Navigation mobile', open: 'Ouvrir le menu', close: 'Fermer le menu' },
  ar: { accueil: 'الرئيسية', 'a-propos': 'عن النادي', evenements: 'الفعاليات', actualites: 'الأخبار', annonces: 'الإعلانات', galerie: 'المعرض', contact: 'اتصل بنا',
    board: 'مساحة مجلس النادي', join: 'انضم إلى النادي', subtitle: 'النادي الطلابي · ESTIN', nav: 'التنقل الرئيسي', mobile: 'التنقل على الهاتف', open: 'فتح القائمة', close: 'إغلاق القائمة' },
};

export default function Navbar({ activePath = '/', onLoginClick, onJoinClick }) {
  const [isMobileOpen, setIsMobileOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);
  const [logoutError, setLogoutError] = useState('');
  const { isAuthenticated, isBoardMember, logout } = useAuth();
  const { language, t, message } = useIdentityCopy();
  const text = navCopy[language];

  useEffect(() => {
    const handleScroll = () => {
      setScrolled(window.scrollY > 12);
    };
    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  const closeMobile = () => setIsMobileOpen(false);
  const signOut = async () => {
    setLogoutError('');
    try { await logout(); } catch (error) { setLogoutError(error.code || 'unavailable'); }
  };

  return (
    <header className={`${styles.navbar} ${scrolled ? styles.navbarScrolled : ''}`}>
      <div className={styles.container}>
        {/* Brand */}
        <a href="#/" className={styles.brand} onClick={closeMobile}>
          <span className={styles.logoFrame}>
            <img src={clubLogo} alt="" className={styles.brandLogo} />
          </span>
          <span className={styles.brandName}>
            <span className={styles.brandTitle}>LDC</span>
            <span className={styles.brandSubtitle}>{text.subtitle}</span>
          </span>
        </a>

        {/* Desktop Nav Items */}
        <nav className={styles.navLinks} aria-label={text.nav}>
          {NAV_LINKS.map((item) => {
            const isActive = item.match(activePath);
            return (
              <a
                key={item.id}
                href={item.href}
                onClick={closeMobile}
                aria-current={isActive ? 'page' : undefined}
                className={`${styles.link} ${isActive ? styles.linkActive : ''}`}
              >
                {text[item.id]}
              </a>
            );
          })}
        </nav>

        {/* Right side actions */}
        <div className={styles.actions}>
          <LanguageSwitcher />
          {isAuthenticated ? (
            <>
              {isBoardMember && (
                <a href="#/bureau" className={styles.boardBadgeLink}>
                  {text.board}
                </a>
              )}
              <a href="#/membre/profil" className={styles.userPill}>{t.profile}</a>
              <button type="button" className={styles.loginLinkBtn} onClick={signOut}>
                {t.logout}
              </button>
            </>
          ) : (
            <>
              <a
                href="#/connexion"
                className={styles.loginLink}
                onClick={(e) => {
                  if (onLoginClick) {
                    e.preventDefault();
                    onLoginClick();
                  }
                }}
              >
                {t.login}
              </a>

              <a
                href="#rejoindre"
                className={styles.ctaBtn}
                onClick={(e) => {
                  if (onJoinClick) {
                    e.preventDefault();
                    onJoinClick();
                  }
                }}
              >
                {text.join}
              </a>
            </>
          )}

          {/* Hamburger for mobile */}
          <button
            type="button"
            className={styles.mobileToggle}
            onClick={() => setIsMobileOpen((prev) => !prev)}
            aria-label={isMobileOpen ? text.close : text.open}
            aria-expanded={isMobileOpen}
          >
            {isMobileOpen ? (
              <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <line x1="18" y1="6" x2="6" y2="18" />
                <line x1="6" y1="6" x2="18" y2="18" />
              </svg>
            ) : (
              <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <line x1="3" y1="6" x2="21" y2="6" />
                <line x1="3" y1="12" x2="21" y2="12" />
                <line x1="3" y1="18" x2="21" y2="18" />
              </svg>
            )}
          </button>
        </div>
      </div>

      {isMobileOpen && (
        <nav className={styles.mobileMenu} aria-label={text.mobile}>
          {NAV_LINKS.map((item) => {
            const isActive = item.match(activePath);
            return (
              <a
                key={item.id}
                href={item.href}
                className={`${styles.mobileLink} ${isActive ? styles.mobileLinkActive : ''}`}
                onClick={closeMobile}
              >
                {text[item.id]}
              </a>
            );
          })}
          <div className={styles.mobileDivider} />
          {isAuthenticated ? (
            <>
              <a href="#/membre/profil" className={styles.mobileLoginLink} onClick={closeMobile}>{t.profile}</a>
              {isBoardMember && (
                <a href="#/bureau/messages" className={styles.mobileLoginLink} onClick={closeMobile}>
                  {text.board}
                </a>
              )}
              <button
                type="button"
                className={styles.mobileCtaBtn}
                onClick={() => {
                  closeMobile();
                  void signOut();
                }}
              >
                {t.logout}
              </button>
            </>
          ) : (
            <>
              <a
                href="#/connexion"
                className={styles.mobileLoginLink}
                onClick={(e) => {
                  closeMobile();
                  if (onLoginClick) {
                    e.preventDefault();
                    onLoginClick();
                  }
                }}
              >
                {t.login}
              </a>
              <a
                href="#rejoindre"
                className={styles.mobileCta}
                onClick={(e) => {
                  closeMobile();
                  if (onJoinClick) {
                    e.preventDefault();
                    onJoinClick();
                  }
                }}
              >
                {text.join}
              </a>
            </>
          )}
        </nav>
      )}
      {logoutError && <p role="alert">{message(logoutError)}</p>}
    </header>
  );
}
