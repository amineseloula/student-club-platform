import { useCallback, useState } from 'react';
import { DashboardLayout } from './components/layout/DashboardLayout';
import { useAuth } from '../context/useAuth';
import { useIdentityCopy } from '../context/useIdentityCopy';
import { Confirmation } from '../pages/Identity/Workspace';
import { useConfirmation } from '../pages/Identity/workspaceHooks';
import { ReceiptModal, ReceiptModalData } from './components/ui/ReceiptModal';
import { ToastContainer } from './components/ui/ToastContainer';
import {
  INITIAL_BUDGET_HISTORY,
  INITIAL_CONTACT_MESSAGES,
  INITIAL_EVENT_BUDGETS,
  INITIAL_GALLERY_ALBUMS,
  INITIAL_MEMBERSHIP_FEES,
  INITIAL_NEWS_ARTICLES,
  INITIAL_NOTIFICATIONS,
  INITIAL_REPORTS,
  INITIAL_SITE_CONTENT,
  INITIAL_TRANSACTIONS,
} from './data/mockData';
import { BureauExtraPages } from './pages/bureau/BureauExtraPages';
import { GalleryManagementPage } from './pages/bureau/GalleryManagementPage';
import { NewsManagementPage } from './pages/bureau/NewsManagementPage';
import { SiteContentEditorPage } from './pages/bureau/SiteContentEditorPage';
import ClubSettingsPage from '../pages/admin/ClubSettingsPage.jsx';
import ActivityLogPage from '../pages/admin/ActivityLogPage.jsx';
import AnnualReportPage from '../pages/admin/AnnualReportPage.jsx';
import { BudgetHistoryPage } from './pages/treasurer/BudgetHistoryPage';
import { EventBudgetsPage } from './pages/treasurer/EventBudgetsPage';
import { FinancialDashboardPage } from './pages/treasurer/FinancialDashboardPage';
import { MembershipFeesPage } from './pages/treasurer/MembershipFeesPage';
import { ReportsPage } from './pages/treasurer/ReportsPage';
import { TransactionFormPage } from './pages/treasurer/TransactionFormPage';
import { TransactionsPage } from './pages/treasurer/TransactionsPage';
import {
  AdminSpace,
  AppNotification,
  ContactMessage,
  GalleryAlbum,
  GalleryPhoto,
  GeneratedReport,
  MembershipFee,
  NewsArticle,
  PageId,
  SiteContentState,
  ToastMessage,
  Transaction,
} from './types/ldc';

const BREADCRUMBS: Record<PageId, string> = {
  'vue-financiere': 'Vue financière',
  transactions: 'Transactions',
  'transaction-form': 'Transactions',
  'budgets-evenements': 'Budgets événements',
  'historique-budget': 'Historique budget',
  rapports: 'Rapports',
  cotisations: 'Cotisations',
  'bureau-overview': "Vue d'ensemble",
  'bureau-evenements': 'Événements',
  'bureau-annonces': 'Annonces',
  'bureau-membres': 'Membres',
  'bureau-candidatures': 'Candidatures',
  'bureau-budget': 'Budget',
  'bureau-messages': 'Messages contact',
  actualites: 'Actualités du site',
  galerie: 'Galerie du site',
  'pages-site': 'Pages du site',
  'parametres-club': 'Paramètres du club',
  'journal-activite': 'Journal d’activité',
  'rapport-annuel': 'Rapport annuel',
  'mon-espace-membre': 'Mon espace membre',
};

export function App({ initialPage }: { initialPage?: PageId } = {}) {
  const bureauInitialPages: PageId[] = ['bureau-overview', 'bureau-evenements', 'bureau-annonces', 'bureau-membres', 'bureau-candidatures', 'bureau-budget', 'bureau-messages', 'actualites', 'galerie', 'pages-site', 'parametres-club', 'journal-activite', 'rapport-annuel'];
  const firstPage = initialPage ?? 'vue-financiere';
  const [activeSpace, setActiveSpace] = useState<AdminSpace>(bureauInitialPages.includes(firstPage) ? 'bureau' : 'tresorier');
  const [activePage, setActivePage] = useState<PageId>(firstPage);
  const { logout } = useAuth();
  const { t, message } = useIdentityCopy();
  const logoutConfirmation = useConfirmation();
  const [logoutError, setLogoutError] = useState('');

  // Domain state
  const [transactions, setTransactions] = useState<Transaction[]>(INITIAL_TRANSACTIONS);
  const [editingTransaction, setEditingTransaction] = useState<Transaction | null>(null);
  const [txEventFilter, setTxEventFilter] = useState<string>('');
  const [reports, setReports] = useState<GeneratedReport[]>(INITIAL_REPORTS);
  const [members, setMembers] = useState<MembershipFee[]>(INITIAL_MEMBERSHIP_FEES);
  const [articles, setArticles] = useState<NewsArticle[]>(INITIAL_NEWS_ARTICLES);
  const [albums, setAlbums] = useState<GalleryAlbum[]>(INITIAL_GALLERY_ALBUMS);
  const [siteContent, setSiteContent] = useState<SiteContentState>(INITIAL_SITE_CONTENT);
  const [notifications, setNotifications] = useState<AppNotification[]>(INITIAL_NOTIFICATIONS);
  const [messages, setMessages] = useState<ContactMessage[]>(INITIAL_CONTACT_MESSAGES);

  // UI overlays
  const [receiptModal, setReceiptModal] = useState<ReceiptModalData | null>(null);
  const [toasts, setToasts] = useState<ToastMessage[]>([]);

  const pushToast = useCallback(
    (title: string, description?: string, type: ToastMessage['type'] = 'success') => {
      const id = `toast-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
      setToasts((prev) => [...prev, { id, type, title, description }]);
      window.setTimeout(() => {
        setToasts((prev) => prev.filter((t) => t.id !== id));
      }, 4200);
    },
    []
  );

  const handleDismissToast = useCallback((id: string) => {
    setToasts((prev) => prev.filter((t) => t.id !== id));
  }, []);

  const handleSwitchSpace = (space: AdminSpace) => {
    setActiveSpace(space);
    setActivePage(space === 'tresorier' ? 'vue-financiere' : 'actualites');
    pushToast(
      space === 'tresorier' ? 'Espace Trésorier activé' : 'Espace Bureau activé',
      space === 'tresorier'
        ? 'Gestion financière et cotisations LDC.'
        : 'Administration générale et contenu du site public.',
      'info'
    );
  };

  const handleNavigate = (page: PageId, space?: AdminSpace) => {
    if (page === 'mon-espace-membre') {
      window.location.hash = '/membre/profil';
      return;
    }
    if (page === 'bureau-membres' || page === 'bureau-candidatures') {
      window.location.hash = page === 'bureau-membres' ? '/bureau/membres' : '/bureau/candidatures';
      return;
    }
    if (space && space !== activeSpace) {
      setActiveSpace(space);
    }
    if (page !== 'transaction-form') {
      setEditingTransaction(null);
    }
    if (page !== 'transactions') {
      setTxEventFilter('');
    }
    setActivePage(page);
  };

  const handleSaveTransaction = (tx: Transaction, isDraft: boolean) => {
    setTransactions((prev) => {
      const exists = prev.some((item) => item.id === tx.id);
      if (exists) {
        return prev.map((item) => (item.id === tx.id ? tx : item));
      }
      return [tx, ...prev];
    });
    setEditingTransaction(null);
    setActivePage('transactions');
    pushToast(
      isDraft ? 'Brouillon enregistré' : 'Transaction enregistrée',
      `${tx.description} (${tx.amount.toLocaleString('fr-FR').replace(/\u202f/g, ' ')} DZD)`
    );
  };

  const handleMarkMemberPaid = (memberId: string) => {
    setMembers((prev) =>
      prev.map((m) =>
        m.id === memberId
          ? { ...m, status: 'payee', paymentDate: '21 avr. 2025' }
          : m
      )
    );
    const target = members.find((m) => m.id === memberId);
    pushToast(
      'Cotisation validée',
      target ? `${target.name} est désormais à jour.` : undefined
    );
  };

  const handleSaveArticle = (article: NewsArticle) => {
    setArticles((prev) => {
      const exists = prev.some((a) => a.id === article.id);
      if (exists) {
        return prev.map((a) => (a.id === article.id ? article : a));
      }
      return [article, ...prev];
    });
    pushToast(
      article.status === 'publie' ? 'Article publié' : 'Brouillon enregistré',
      article.title
    );
  };

  const handleDeleteArticle = (id: string) => {
    const removed = articles.find((a) => a.id === id);
    setArticles((prev) => prev.filter((a) => a.id !== id));
    pushToast('Article supprimé', removed?.title, 'info');
  };

  const handleCreateAlbum = (album: GalleryAlbum) => {
    setAlbums((prev) => [album, ...prev]);
    pushToast('Album créé', album.title);
  };

  const handleUpdateAlbum = (updated: GalleryAlbum) => {
    setAlbums((prev) => prev.map((a) => (a.id === updated.id ? updated : a)));
    pushToast('Album mis à jour', updated.title);
  };

  const handleAddPhotosToAlbum = (albumId: string, newPhotos: GalleryPhoto[]) => {
    setAlbums((prev) =>
      prev.map((a) =>
        a.id === albumId
          ? {
              ...a,
              photoCount: a.photoCount + newPhotos.length,
              updatedAt: 'Mis à jour aujourd’hui',
              photos: [...newPhotos, ...a.photos],
            }
          : a
      )
    );
    pushToast(
      'Photos importées',
      `${newPhotos.length} photo(s) ajoutée(s) à l’album.`
    );
  };

  const handleDeletePhoto = (albumId: string, photoId: string) => {
    setAlbums((prev) =>
      prev.map((a) => {
        if (a.id !== albumId) return a;
        const remaining = a.photos.filter((p) => p.id !== photoId);
        return {
          ...a,
          photoCount: Math.max(0, a.photoCount - 1),
          coverImage:
            remaining.length > 0 && a.photos.find((p) => p.id === photoId)?.url === a.coverImage
              ? remaining[0].url
              : a.coverImage,
          photos: remaining,
        };
      })
    );
    pushToast('Photo retirée', 'L’album a été mis à jour.', 'info');
  };

  function confirmLogout() {
    logoutConfirmation.confirm(t.logout, async () => {
      setLogoutError('');
      try { await logout(); } catch { setLogoutError('unavailable'); }
    });
  }

  return (
    <>
      <DashboardLayout
        activeSpace={activeSpace}
        activePage={activePage}
        breadcrumbLabel={BREADCRUMBS[activePage]}
        notifications={notifications}
        onSwitchSpace={handleSwitchSpace}
        onNavigate={handleNavigate}
        onMarkAllRead={() => {
          setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
          pushToast('Notifications lues', 'Toutes les alertes ont été marquées comme lues.', 'info');
        }}
        onMarkNotificationRead={(id) =>
          setNotifications((prev) =>
            prev.map((n) => (n.id === id ? { ...n, read: true } : n))
          )
        }
        onLogout={confirmLogout}
      >
        {logoutError && <p role="alert">{message(logoutError)}</p>}
        {/* Treasurer Space Pages */}
        {activePage === 'vue-financiere' && (
          <FinancialDashboardPage
            transactions={transactions}
            baseCountDelta={0}
            onNavigate={(page) => handleNavigate(page)}
            onAddTransaction={() => {
              setEditingTransaction(null);
              setActivePage('transaction-form');
            }}
            onEditTransaction={(tx) => {
              setEditingTransaction(tx);
              setActivePage('transaction-form');
            }}
            onOpenReceipt={setReceiptModal}
          />
        )}

        {activePage === 'transactions' && (
          <TransactionsPage
            transactions={transactions}
            initialEventFilter={txEventFilter}
            onClearInitialEventFilter={() => setTxEventFilter('')}
            onAddTransaction={() => {
              setEditingTransaction(null);
              setActivePage('transaction-form');
            }}
            onEditTransaction={(tx) => {
              setEditingTransaction(tx);
              setActivePage('transaction-form');
            }}
            onOpenReceipt={setReceiptModal}
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}

        {activePage === 'transaction-form' && (
          <TransactionFormPage
            editingTransaction={editingTransaction}
            onCancel={() => {
              setEditingTransaction(null);
              setActivePage('transactions');
            }}
            onSave={handleSaveTransaction}
          />
        )}

        {activePage === 'budgets-evenements' && (
          <EventBudgetsPage
            budgets={INITIAL_EVENT_BUDGETS}
            onViewEventTransactions={(eventName) => {
              setTxEventFilter(eventName);
              setActivePage('transactions');
            }}
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}

        {activePage === 'historique-budget' && (
          <BudgetHistoryPage
            entries={INITIAL_BUDGET_HISTORY}
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}

        {activePage === 'rapports' && (
          <ReportsPage
            reports={reports}
            transactions={transactions}
            onGenerateReport={(rep) => setReports((prev) => [rep, ...prev])}
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}

        {activePage === 'cotisations' && (
          <MembershipFeesPage
            members={members}
            onMarkPaid={handleMarkMemberPaid}
            onOpenReceipt={setReceiptModal}
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}

        {/* Bureau Space CMS Pages */}
        {activePage === 'actualites' && (
          <NewsManagementPage
            articles={articles}
            onSaveArticle={handleSaveArticle}
            onDeleteArticle={handleDeleteArticle}
          />
        )}

        {activePage === 'galerie' && (
          <GalleryManagementPage
            albums={albums}
            onCreateAlbum={handleCreateAlbum}
            onUpdateAlbum={handleUpdateAlbum}
            onAddPhotosToAlbum={handleAddPhotosToAlbum}
            onDeletePhoto={handleDeletePhoto}
          />
        )}

        {activePage === 'parametres-club' && (
          <ClubSettingsPage />
        )}

        {activePage === 'journal-activite' && <ActivityLogPage />}

        {activePage === 'rapport-annuel' && <AnnualReportPage />}

        {activePage === 'pages-site' && (
          <SiteContentEditorPage
            publishedContent={siteContent}
            onPublish={(next) => {
              setSiteContent(next);
              pushToast(
                'Modifications publiées',
                'Le contenu du site public LDC est désormais à jour.'
              );
            }}
            onSaveDraft={() =>
              pushToast('Brouillon sauvegardé', 'Vos modifications locales sont conservées.', 'info')
            }
          />
        )}

        {/* Other Bureau & Member Views */}
        {(activePage === 'bureau-overview' ||
          activePage === 'bureau-evenements' ||
          activePage === 'bureau-annonces' ||
          activePage === 'bureau-budget' ||
          activePage === 'bureau-messages') && (
          <BureauExtraPages
            page={activePage}
            articles={articles}
            albums={albums}
            events={INITIAL_EVENT_BUDGETS}
            messages={messages}
            onNavigate={handleNavigate}
            onMarkMessageRead={(id) =>
              setMessages((prev) =>
                prev.map((m) => (m.id === id ? { ...m, unread: false } : m))
              )
            }
            onNotify={(title, desc) => pushToast(title, desc)}
          />
        )}
      </DashboardLayout>

      <ReceiptModal
        receipt={receiptModal}
        onClose={() => setReceiptModal(null)}
        onDownloaded={() =>
          pushToast('Justificatif téléchargé', receiptModal?.filename)
        }
      />

      <Confirmation confirmation={logoutConfirmation} />

      <ToastContainer toasts={toasts} onDismiss={handleDismissToast} />
    </>
  );
}

export default App;
