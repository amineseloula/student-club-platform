import { useState } from 'react';
import AuthModal from './components/AuthModal/AuthModal';
import BoardLayout from './components/BoardLayout/BoardLayout';
import PublicLayout from './components/PublicLayout/PublicLayout';
import RequireAccount from './components/RequireAccount/RequireAccount';
import RequireBoardAuth from './components/RequireBoardAuth/RequireBoardAuth';
import { AuthProvider } from './context/AuthContext';
import { LocaleProvider } from './context/LocaleProvider';
import { matchRoute, useHashPath } from './router/hashRouter';

// Public Pages (Pages 1–9)
import LandingPage from './pages/LandingPage/LandingPage';
import AboutPage from './pages/public/About/AboutPage';
import PublicEventsPage from './pages/public/Events/PublicEventsPage';
import PublicEventDetailsPage from './pages/public/EventDetails/PublicEventDetailsPage';
import NewsListPage from './pages/public/News/NewsListPage';
import NewsDetailPage from './pages/public/NewsDetail/NewsDetailPage';
import ManagedContent from './pages/public/ManagedContent';
import GalleryPage from './pages/public/Gallery/GalleryPage';
import PrivacyPolicyPage from './pages/public/PrivacyPolicy/PrivacyPolicyPage';

// Board Pages (including Page 52 – Contact Messages Inbox)
import BoardDashboard from './pages/board/Dashboard/BoardDashboard';
import EventsListPage from './pages/board/EventsList/EventsListPage';
import EventFormPage from './pages/board/EventForm/EventFormPage';
import EventManagePage from './pages/board/EventManage/EventManagePage';
import BudgetPage from './pages/board/Budget/BudgetPage';
import ContentMediaWorkspace from './pages/board/ContentMedia/ContentMediaWorkspace';
import MemberLayout from './components/MemberLayout/MemberLayout';
import MemberDashboard from './pages/member/Dashboard/MemberDashboard';
import MyEventsPage from './pages/member/MyEvents/MyEventsPage';
import EventDetailsPage from './pages/member/EventDetails/EventDetailsPage';
import MyQrCodePage from './pages/member/MyQrCode/MyQrCodePage';
import EventFeedbackPage from './pages/member/EventFeedback/EventFeedbackPage';
import AttendanceCertificatePage from './pages/member/AttendanceCertificate/AttendanceCertificatePage';
import { AnnouncementFeed, AnnouncementManagement, PublicAnnouncements } from './pages/Communications/Announcements';
import { ContactInquiry, StaffCorrespondence } from './pages/Communications/Correspondence';
import { NotificationHistory, NotificationPreferences } from './pages/Communications/Notifications';
import { contentScopes } from './services/contentApi';
import { commsScopes } from './pages/Communications/communicationState';
import ProfilePage from './pages/member/Profile/ProfilePage';
import SettingsPage from './pages/member/Settings/SettingsPage';
import RegistrationConfirmedPage from './pages/member/RegistrationConfirmed/RegistrationConfirmedPage';
import AdminApp from './admin/App';
import AuthPage from './pages/Auth/AuthPage';
import ClubSettingsPage from './pages/admin/ClubSettingsPage';
import { BoardVerificationPage, StudentVerificationPage } from './pages/Identity/VerificationPages';
import { CalendarPage, MembershipPage, MembershipReviewPage } from './pages/Identity/MembershipWorkspace';
import { GovernancePage, StrongAuthenticationPage } from './pages/Identity/GovernanceWorkspace';
import { AuditPage, DirectoryPage } from './pages/Identity/DirectoryJournal';
import { SecurityPage } from './pages/Identity/SecurityWorkspace';
import { AccountPage, LifecyclePage, PrivacyReviewPage } from './pages/Identity/AccountWorkspace';
import { scopes } from './pages/Identity/workspaceHooks';
import StatusPage from './pages/Status/StatusPage';

const MEMBER_PAGES_WITH_LAYOUT = new Set([
  EventFeedbackPage,
  AttendanceCertificatePage,
  ProfilePage,
  SettingsPage,
  RegistrationConfirmedPage,
]);

const ROUTES = [
  // Authentication and status pages (Pages 10–17)
  { path: '/connexion', type: 'auth', mode: 'login' },
  { path: '/inscription', type: 'auth', mode: 'signup' },
  { path: '/inscription/identifiant', type: 'auth', mode: 'enroll' },
  { path: '/mot-de-passe-oublie', type: 'auth', mode: 'forgot' },
  { path: '/reinitialiser-mot-de-passe', type: 'auth', mode: 'reset' },
  { path: '/verification-email', type: 'auth', mode: 'confirm' },
  { path: '/candidature/en-attente', type: 'status', kind: 'pending' },
  { path: '/candidature/refusee', type: 'status', kind: 'rejected' },
  { path: '/403', type: 'status', kind: '403' },

  // Public Website
  { path: '/', type: 'home' },
  { path: '/accueil', type: 'home' },
  { path: '/a-propos', type: 'public', component: AboutPage },
  { path: '/evenements', type: 'public', component: PublicEventsPage },
  { path: '/evenements/:id', type: 'public', component: PublicEventDetailsPage },
  { path: '/actualites', type: 'public', component: NewsListPage },
  { path: '/actualites/:id', type: 'public', component: NewsDetailPage },
  { path: '/galerie/:id', type: 'public', component: GalleryPage },
  { path: '/galerie', type: 'public', component: GalleryPage },
  { path: '/contact', type: 'public', component: ContactInquiry },
  { path: '/annonces', type: 'public', component: PublicAnnouncements },
  { path: '/annonces/:id', type: 'public', component: PublicAnnouncements },
  { path: '/confidentialite', type: 'public', component: PrivacyPolicyPage },

  // Member area (Pages 18–28 and 53)
  { path: '/membre', type: 'member', activePage: 'dashboard', breadcrumbTitle: 'Tableau de bord', component: MemberDashboard },
  { path: '/membre/evenements', type: 'member', activePage: 'events', breadcrumbTitle: 'Mes événements', component: MyEventsPage },
  { path: '/membre/evenements/:id', type: 'member', activePage: 'events', breadcrumbTitle: 'Détails de l’événement', component: EventDetailsPage },
  { path: '/membre/evenements/:id/qr', type: 'member', activePage: 'events', breadcrumbTitle: 'Mon billet', component: MyQrCodePage },
  { path: '/membre/evenements/:id/avis', type: 'member', activePage: 'events', breadcrumbTitle: 'Avis sur l’événement', component: EventFeedbackPage },
  { path: '/membre/evenements/:id/attestation', type: 'member', activePage: 'events', breadcrumbTitle: 'Attestation de présence', component: AttendanceCertificatePage },
  { path: '/membre/inscription-confirme', type: 'member', activePage: 'events', breadcrumbTitle: 'Inscription confirmée', component: RegistrationConfirmedPage },
  { path: '/membre/annonces', type: 'member', allowNonmember: true, activePage: 'announcements', component: AnnouncementFeed },
  { path: '/membre/annonces/:id', type: 'member', allowNonmember: true, activePage: 'announcements', component: AnnouncementFeed },
  { path: '/membre/notifications', type: 'member', allowNonmember: true, activePage: 'notifications', component: NotificationHistory },
  { path: '/membre/notifications/preferences', type: 'member', allowNonmember: true, activePage: 'notifications', component: NotificationPreferences },
  { path: '/membre/profil', type: 'member', activePage: 'profile', breadcrumbTitle: 'Mon profil', component: ProfilePage },
  { path: '/membre/verification', type: 'studentVerification' },
  { path: '/membre/adhesion', type: 'identity', component: MembershipPage },
  { path: '/membre/compte', type: 'identity', component: AccountPage },
  { path: '/membre/gouvernance', type: 'identity', component: GovernancePage },
  { path: '/membre/authentification-forte', type: 'identity', component: StrongAuthenticationPage },
  { path: '/membre/securite', type: 'identity', component: SecurityPage },
  { path: '/membre/parametres', type: 'member', activePage: 'settings', breadcrumbTitle: 'Paramètres', component: SettingsPage },

  // Board Administration (Protected)
  { path: '/bureau', type: 'board', activePage: 'overview', breadcrumbTitle: 'Overview', component: BoardDashboard },
  { path: '/bureau/evenements', type: 'board', activePage: 'events', breadcrumbTitle: 'Events', component: EventsListPage },
  { path: '/bureau/evenements/nouveau', type: 'board', activePage: 'events', breadcrumbTitle: 'New event', component: EventFormPage },
  { path: '/bureau/evenements/:id', type: 'board', activePage: 'events', breadcrumbTitle: 'Manage event', component: EventManagePage },
  { path: '/bureau/evenements/:id/modifier', type: 'board', activePage: 'events', breadcrumbTitle: 'Edit event', component: EventFormPage },
  { path: '/bureau/contenu-media', type: 'contentStaff', activePage: 'content', capabilities: contentScopes, component: ContentMediaWorkspace },
  { path: '/bureau/annonces', type: 'communicationsStaff', activePage: 'announcements', capabilities: [commsScopes.edit, commsScopes.publish], component: AnnouncementManagement },
  { path: '/bureau/annonces/edition/:saved', type: 'communicationsStaff', activePage: 'announcements', capabilities: [commsScopes.edit, commsScopes.publish], component: AnnouncementManagement },
  { path: '/bureau/annonces/nouvelle', type: 'communicationsStaff', activePage: 'announcements', capabilities: [commsScopes.edit], component: AnnouncementManagement, props: { newDraft: true } },
  { path: '/bureau/annonces/:id/modifier', type: 'communicationsStaff', activePage: 'announcements', capabilities: [commsScopes.edit], component: AnnouncementManagement },
  { path: '/bureau/membres', type: 'identity', capabilities: [scopes.accounts, scopes.directory], component: DirectoryPage },
  { path: '/bureau/membres/:id', type: 'identity', capabilities: [scopes.accounts], component: LifecyclePage },
  { path: '/bureau/candidatures', type: 'identity', capabilities: [scopes.membership], component: MembershipReviewPage },
  { path: '/bureau/calendrier', type: 'identity', capabilities: [scopes.calendar], component: CalendarPage },
  { path: '/bureau/gouvernance', type: 'identity', capabilities: [scopes.roles, scopes.succession, scopes.audit], component: GovernancePage },
  { path: '/bureau/confidentialite', type: 'identity', capabilities: [scopes.privacy], component: PrivacyReviewPage },
  { path: '/bureau/comptes', type: 'identity', capabilities: [scopes.accounts], component: LifecyclePage },
  { path: '/bureau/comptes/:id', type: 'identity', capabilities: [scopes.accounts], component: LifecyclePage },
  { path: '/bureau/budget', type: 'board', activePage: 'budget', breadcrumbTitle: 'Budget', component: BudgetPage },
  { path: '/bureau/messages', type: 'communicationsStaff', activePage: 'messages', capabilities: [commsScopes.readInbox], component: StaffCorrespondence },
  { path: '/bureau/messages/revision', type: 'communicationsStaff', activePage: 'messages', capabilities: [commsScopes.readInbox], component: StaffCorrespondence, props: { review: true } },
  { path: '/bureau/messages/:id', type: 'communicationsStaff', activePage: 'messages', capabilities: [commsScopes.readInbox], component: StaffCorrespondence },
  { path: '/bureau/verifications', type: 'boardVerification' },
  { path: '/bureau/actualites', type: 'contentStaff', activePage: 'content', capabilities: contentScopes, component: ContentMediaWorkspace },
  { path: '/bureau/galerie', type: 'contentStaff', activePage: 'content', capabilities: contentScopes, component: ContentMediaWorkspace },
  { path: '/bureau/pages', type: 'contentStaff', activePage: 'content', capabilities: contentScopes, component: ContentMediaWorkspace },
  { path: '/bureau/activite', type: 'identity', capabilities: [scopes.audit], component: AuditPage },
  { path: '/bureau/rapport', type: 'admin', adminPage: 'rapport-annuel', breadcrumbTitle: 'Rapport annuel' },
  { path: '/bureau/parametres', type: 'identity', capabilities: [scopes.clubSettings], component: ClubSettingsPage },

  // Treasurer area (Pages 42–48)
  { path: '/administration', type: 'admin', adminPage: 'vue-financiere', breadcrumbTitle: 'Vue financière' },
  { path: '/administration/transactions', type: 'admin', adminPage: 'transactions', breadcrumbTitle: 'Transactions' },
  { path: '/administration/transactions/nouveau', type: 'admin', adminPage: 'transaction-form', breadcrumbTitle: 'Ajouter une transaction' },
  { path: '/administration/budgets-evenements', type: 'admin', adminPage: 'budgets-evenements', breadcrumbTitle: 'Budgets événements' },
  { path: '/administration/historique', type: 'admin', adminPage: 'historique-budget', breadcrumbTitle: 'Historique budget' },
  { path: '/administration/rapports', type: 'admin', adminPage: 'rapports', breadcrumbTitle: 'Rapports' },
  { path: '/administration/cotisations', type: 'admin', adminPage: 'cotisations', breadcrumbTitle: 'Cotisations' },
];

function AppContent() {
  const rawPath = useHashPath();
  const [authModal, setAuthModal] = useState({
    isOpen: false,
    initialTab: 'login',
    subtitle: '',
    onSuccess: null,
  });

  const openLoginModal = (options = {}) => {
    setAuthModal({
      isOpen: true,
      initialTab: 'login',
      subtitle: options.subtitle || '',
      onSuccess: options.onSuccess || null,
    });
  };

  const openJoinModal = (options = {}) => {
    setAuthModal({
      isOpen: true,
      initialTab: 'register',
      subtitle: options.subtitle || '',
      onSuccess: options.onSuccess || null,
    });
  };

  const closeAuthModal = () => {
    setAuthModal((prev) => ({ ...prev, isOpen: false, onSuccess: null }));
  };

  // Support empty hash or in-page section anchors (#equipe, #rejoindre, etc.) on the Home Page
  const normalizedPath = !rawPath || !rawPath.startsWith('/') ? '/' : rawPath;
  const matched = matchRoute(ROUTES, normalizedPath);

  let screen = null;

  if (!matched) {
    screen = <StatusPage kind="404" />;
  } else if (matched.route.type === 'auth') {
    screen = <AuthPage mode={matched.route.mode} />;
  } else if (matched.route.type === 'status') {
    screen = <StatusPage kind={matched.route.kind} />;
  } else if (matched.route.type === 'home') {
    screen = (
      <LandingPage
        onLoginClick={() => openLoginModal()}
        onJoinClick={() => openJoinModal()}
      />
    );
  } else if (matched.route.type === 'public') {
    const PageComponent = matched.route.component;
    screen = (
      <PublicLayout
        activePath={normalizedPath}
        onLoginClick={() => openLoginModal()}
        onJoinClick={() => openJoinModal()}
      >
        {normalizedPath === '/contact' && <ManagedContent kind="section" section="contact" compact />}
        <PageComponent params={matched.params} onRequireAuth={openLoginModal} />
      </PublicLayout>
    );
  } else if (matched.route.type === 'studentVerification') {
    screen = <RequireAccount><StudentVerificationPage /></RequireAccount>;
  } else if (matched.route.type === 'boardVerification') {
    screen = <RequireAccount review><BoardVerificationPage /></RequireAccount>;
  } else if (matched.route.type === 'identity') {
    const PageComponent = matched.route.component;
    screen = <RequireAccount capabilities={matched.route.capabilities} strong={Boolean(matched.route.capabilities)}>
      <PageComponent key={normalizedPath} params={matched.params} />
    </RequireAccount>;
  } else if (['communicationsStaff', 'contentStaff'].includes(matched.route.type)) {
    const StaffPage = matched.route.component;
    screen = <RequireAccount capabilities={matched.route.capabilities}>
      <BoardLayout activePage={matched.route.activePage}>
        <StaffPage key={normalizedPath} params={matched.params} {...matched.route.props} />
      </BoardLayout>
    </RequireAccount>;
  } else if (matched.route.type === 'board') {
    const BoardPageComponent = matched.route.component;
    screen = (
      <RequireBoardAuth onOpenLogin={openLoginModal}>
        <BoardLayout
          activePage={matched.route.activePage}
          breadcrumbTitle={matched.route.breadcrumbTitle}
        >
          <BoardPageComponent params={matched.params} />
        </BoardLayout>
      </RequireBoardAuth>
    );
  } else if (matched.route.type === 'member') {
    const MemberPageComponent = matched.route.component;
    const memberPage = <MemberPageComponent params={matched.params} />;
    screen = MEMBER_PAGES_WITH_LAYOUT.has(MemberPageComponent) ? memberPage : (
      <MemberLayout
        activePage={matched.route.activePage}
        breadcrumbTitle={matched.route.breadcrumbTitle}
        sidebarProps={{
          memberSpaceLabel: 'Mon espace membre',
        }}
        headerProps={{
          roleBadge: 'Membre',
          roleBadgeTone: 'success',
          userRole: 'Membre actif',
        }}
      >
        {memberPage}
      </MemberLayout>
    );
    screen = <RequireAccount member={!matched.route.allowNonmember && MemberPageComponent !== ProfilePage}>{screen}</RequireAccount>;
  } else if (matched.route.type === 'admin') {
    const adminPageMap = {};
    screen = <RequireBoardAuth onOpenLogin={openLoginModal}>
      <AdminApp key={matched.route.adminPage} initialPage={adminPageMap[matched.route.adminPage] || matched.route.adminPage} />
    </RequireBoardAuth>;
  }

  return (
    <>
      {screen}
      <AuthModal
        key={`${authModal.isOpen}-${authModal.initialTab}`}
        isOpen={authModal.isOpen}
        initialTab={authModal.initialTab}
        subtitle={authModal.subtitle}
        onClose={closeAuthModal}
        onSuccess={authModal.onSuccess}
      />
    </>
  );
}

export default function App() {
  return (
    <AuthProvider>
      <LocaleProvider><AppContent /></LocaleProvider>
    </AuthProvider>
  );
}
