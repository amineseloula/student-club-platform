import MemberLayout from '../MemberLayout/MemberLayout';
import Icon from '../Icon/Icon';
import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { workspaceCopy } from '../../pages/Identity/workspaceCopy';
import { completionCopy } from '../../pages/Identity/completionCopy';
import { hasScope, scopes } from '../../pages/Identity/workspaceHooks';
import { useCommsCopy } from '../../pages/Communications/communicationCopy';
import { commsScopes } from '../../pages/Communications/communicationState';

const BOARD_NAV_ITEMS = [
  { id: 'overview',      label: 'Overview',         href: '#/bureau',               icon: <Icon name="home" /> },
  { id: 'events',        label: 'Events',           href: '#/bureau/evenements',    icon: <Icon name="calendar" /> },
  { id: 'budget',        label: 'Budget',           href: '#/bureau/budget',        icon: <Icon name="wallet" /> },
  { id: 'news',          label: 'Site news',        href: '#/bureau/actualites',    icon: <Icon name="pencil" /> },
  { id: 'gallery',       label: 'Site gallery',     href: '#/bureau/galerie',       icon: <Icon name="upload" /> },
  { id: 'pages',         label: 'Site pages',       href: '#/bureau/pages',         icon: <Icon name="file" /> },
];

const BOARD_SIDEBAR = {
  navItems: BOARD_NAV_ITEMS,
  sectionTitle: 'Board Space',
  statusCard: {
    title: 'LDC',
    status: 'Account access',
  },
  memberSpaceLabel: 'My member space',
  logoutLabel: 'Log out',
};

const BOARD_HEADER = {
  roleBadge: 'Board',
  roleBadgeTone: 'info',
  userRole: 'Board',
};

export default function BoardLayout({ activePage = 'overview', breadcrumbTitle = 'Overview', statusCard, headerProps, children }) {
  const { account } = useAuth();
  const { language, t } = useIdentityCopy();
  const { t: comms } = useCommsCopy();
  const copy = workspaceCopy(language);
  const labels = completionCopy(language);
  const actions = [
    [scopes.membership, 'applications', copy.applications, 'candidatures', 'file'],
    [scopes.calendar, 'calendar', copy.calendar, 'calendrier', 'calendar'],
    [scopes.clubSettings, 'club-settings', labels.clubSettings, 'parametres', 'pencil'],
    [scopes.accounts, 'accounts', labels.accounts, 'membres', 'users'],
    [scopes.directory, 'directory', labels.directory, 'membres', 'users'],
    [scopes.audit, 'activity', labels.journal, 'activite', 'file'],
    [scopes.privacy, 'privacy', copy.privacyQueue, 'confidentialite', 'file'],
  ];
  const navItems = [...BOARD_NAV_ITEMS];
  if ([commsScopes.edit, commsScopes.publish].some((scope) => hasScope(account, scope))) {
    navItems.push({ id: 'announcements', label: comms('manage'), href: '#/bureau/annonces', icon: <Icon name="megaphone" /> });
  }
  if (hasScope(account, commsScopes.readInbox)) {
    navItems.push({ id: 'messages', label: comms('inbox'), href: '#/bureau/messages', icon: <Icon name="bell" /> });
  }
  if (account?.review_mfa_required || account?.permissions?.some((item) => item.permission === 'identity.verification.review')) {
    navItems.push({ id: 'verifications', label: t.review, href: '#/bureau/verifications', icon: <Icon name="file" /> });
  }
  for (const [scope, id, label, route, icon] of actions) {
    if (hasScope(account, scope) && !navItems.some((item) => item.href === `#/bureau/${route}`)) {
      navItems.push({ id, label, href: `#/bureau/${route}`, icon: <Icon name={icon} /> });
    }
  }
  if ([scopes.roles, scopes.succession, scopes.audit].some((scope) => hasScope(account, scope))) {
    navItems.push({ id: 'governance', label: copy.governance, href: '#/bureau/gouvernance', icon: <Icon name="users" /> });
  }
  return (
    <MemberLayout
      activePage={activePage}
      breadcrumbTitle={navItems.find(({ id }) => id === activePage && ['announcements', 'messages'].includes(id))?.label || breadcrumbTitle}
      sidebarProps={{ ...BOARD_SIDEBAR, navItems, statusCard: statusCard || BOARD_SIDEBAR.statusCard }}
      headerProps={{ ...BOARD_HEADER, ...headerProps }}
    >
      {children}
    </MemberLayout>
  );
}
