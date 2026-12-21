import logo from '../../assets/logo.jpg';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import LanguageSwitcher from '../../components/LanguageSwitcher/LanguageSwitcher';
import { navigate } from '../../router/hashRouter';
import AuthForm from './AuthForm';
import styles from './AuthPage.module.css';

export default function AuthPage({ mode = 'login' }) {
  const { t } = useIdentityCopy();
  return <main className={styles.page}>
    <aside className={styles.visual}>
      <a href="#/" className={styles.brand} aria-label={t.home}>
        <img src={logo} alt="" />
        <div><strong>LDC</strong><span>BY ESTIN · BÉJAÏA</span></div>
      </a>
    </aside>
    <section className={styles.panel}>
      <header><a href="#/">{t.home}</a><LanguageSwitcher /></header>
      <div className={styles.formWrap}>
        <h1>{t[mode]}</h1>
        <AuthForm key={mode} mode={mode} onSignedIn={() => navigate('/membre/profil')} />
        {mode === 'login' && <p className={styles.alt}><a href="#/inscription">{t.signup}</a></p>}
        {(mode === 'signup' || mode === 'forgot') && <p className={styles.alt}><a href="#/connexion">{t.login}</a></p>}
      </div>
    </section>
  </main>;
}
