import React, { useState } from 'react';
import { Calendar, Mail, Megaphone, Wallet } from 'lucide-react';
import {
  ContactMessage,
  EventBudget,
  GalleryAlbum,
  NewsArticle,
  PageId,
} from '../../types/ldc';
import { formatDzd } from '../../utils/formatters';
import { PrimaryButton, SecondaryButton } from '../../components/ui/Buttons';
import { PageHeader } from '../../components/ui/PageHeader';
import { StatusBadge } from '../../components/ui/StatusBadge';
import { SummaryCard } from '../../components/ui/SummaryCard';

interface BureauExtraPagesProps {
  page: PageId;
  articles: NewsArticle[];
  albums: GalleryAlbum[];
  events: EventBudget[];
  messages: ContactMessage[];
  onNavigate: (page: PageId, space?: 'tresorier' | 'bureau') => void;
  onMarkMessageRead: (id: string) => void;
  onNotify: (title: string, description?: string) => void;
}

export const BureauExtraPages: React.FC<BureauExtraPagesProps> = ({
  page,
  articles,
  albums,
  events,
  messages,
  onNavigate,
  onMarkMessageRead,
  onNotify,
}) => {
  const [announcementText, setAnnouncementText] = useState('');
  const [announcements, setAnnouncements] = useState([
    {
      id: 'ann-1',
      title: 'Inscriptions ouvertes · Sortie Lac Noir',
      audience: 'Tous les membres',
      date: '19 avr. 2025',
    },
    {
      id: 'ann-2',
      title: 'Réunion préparatoire SmashIT 2025',
      audience: 'Pôle Sport & Logistique',
      date: '15 avr. 2025',
    },
  ]);

  if (page === 'bureau-overview') {
    return (
      <div className="space-y-6 animate-fade-slide">
        <PageHeader
          title="Vue d'ensemble Bureau"
          subtitle="Pilotage administratif et éditorial du club LDC by ESTIN."
          actions={
            <PrimaryButton onClick={() => onNavigate('actualites')}>
              Gérer les actualités
            </PrimaryButton>
          }
        />

        <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
          <SummaryCard
            title="Articles publiés"
            value={String(articles.filter((a) => a.status === 'publie').length)}
            subtitle={`${articles.length} articles au total`}
          />
          <SummaryCard
            title="Albums galerie"
            value={String(albums.length)}
            subtitle={`${albums.reduce((s, a) => s + a.photoCount, 0)} photos en ligne`}
          />
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
          <button
            type="button"
            onClick={() => onNavigate('actualites')}
            className="text-left bg-white border border-[#E6D9C4] rounded-2xl p-5 shadow-card hover:shadow-elevated transition cursor-pointer"
          >
            <StatusBadge label="SITE PUBLIC" variant="blue" />
            <h3 className="font-editorial text-lg font-bold text-[#203F52] mt-3">
              Actualités du site
            </h3>
            <p className="text-xs text-[#6D818E] mt-1">
              Publiez de nouveaux articles et gérez les brouillons.
            </p>
          </button>

          <button
            type="button"
            onClick={() => onNavigate('galerie')}
            className="text-left bg-white border border-[#E6D9C4] rounded-2xl p-5 shadow-card hover:shadow-elevated transition cursor-pointer"
          >
            <StatusBadge label="MÉDIAS" variant="green" />
            <h3 className="font-editorial text-lg font-bold text-[#203F52] mt-3">
              Galerie du site
            </h3>
            <p className="text-xs text-[#6D818E] mt-1">
              Créez des albums et importez les photos des événements.
            </p>
          </button>

          <button
            type="button"
            onClick={() => onNavigate('pages-site')}
            className="text-left bg-white border border-[#E6D9C4] rounded-2xl p-5 shadow-card hover:shadow-elevated transition cursor-pointer"
          >
            <StatusBadge label="CMS" variant="orange" />
            <h3 className="font-editorial text-lg font-bold text-[#203F52] mt-3">
              Pages du site
            </h3>
            <p className="text-xs text-[#6D818E] mt-1">
              Éditez les textes Accueil, À propos, Bureau et Contact.
            </p>
          </button>
        </div>
      </div>
    );
  }

  if (page === 'bureau-evenements') {
    return (
      <div className="space-y-6 animate-fade-slide">
        <PageHeader
          title="Événements du club"
          subtitle="Calendrier et suivi organisationnel des activités."
          actions={
            <SecondaryButton
              icon={<Wallet className="w-4 h-4" />}
              onClick={() => onNavigate('budgets-evenements', 'tresorier')}
            >
              Voir les budgets
            </SecondaryButton>
          }
        />
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {events.map((ev) => (
            <div
              key={ev.id}
              className="bg-white border border-[#E6D9C4] rounded-2xl p-5 shadow-card flex items-center justify-between gap-4"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-10 h-10 rounded-xl bg-[#E6F2FA] text-[#4A9BD5] flex items-center justify-center">
                  <Calendar className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="font-editorial text-base font-bold text-[#203F52]">{ev.name}</h3>
                  <p className="text-xs text-[#6D818E]">
                    Budget alloué : {formatDzd(ev.planned)}
                  </p>
                </div>
              </div>
              <StatusBadge
                label={ev.actual > 0 ? 'En cours' : 'Planifié'}
                variant={ev.actual > 0 ? 'green' : 'gray'}
              />
            </div>
          ))}
        </div>
      </div>
    );
  }

  if (page === 'bureau-annonces') {
    return (
      <div className="space-y-6 animate-fade-slide">
        <PageHeader
          title="Annonces internes"
          subtitle="Diffusez des communications aux membres du club."
        />
        <div className="bg-white border border-[#E6D9C4] rounded-2xl p-6 shadow-card space-y-4">
          <label className="block text-xs font-bold text-[#203F52]">Nouvelle annonce</label>
          <div className="flex flex-col sm:flex-row gap-3">
            <input
              type="text"
              value={announcementText}
              onChange={(e) => setAnnouncementText(e.target.value)}
              placeholder="Ex : Permanence bureau jeudi à 12h30..."
              className="flex-1 px-3.5 py-2.5 rounded-xl border border-[#E6D9C4] text-sm text-[#203F52]"
            />
            <PrimaryButton
              icon={<Megaphone className="w-4 h-4" />}
              onClick={() => {
                if (!announcementText.trim()) return;
                setAnnouncements((prev) => [
                  {
                    id: `ann-${Date.now()}`,
                    title: announcementText.trim(),
                    audience: 'Tous les membres',
                    date: '21 avr. 2025',
                  },
                  ...prev,
                ]);
                setAnnouncementText('');
                onNotify('Annonce publiée', 'Visible dans l’espace membre.');
              }}
            >
              Publier
            </PrimaryButton>
          </div>
        </div>
        <div className="space-y-3">
          {announcements.map((a) => (
            <div
              key={a.id}
              className="bg-white border border-[#E6D9C4] rounded-2xl p-5 shadow-card flex items-center justify-between gap-4"
            >
              <div>
                <h3 className="font-editorial text-base font-bold text-[#203F52]">{a.title}</h3>
                <p className="text-xs text-[#6D818E] mt-0.5">
                  {a.audience} · {a.date}
                </p>
              </div>
              <StatusBadge label="DIFFUSÉE" variant="green" />
            </div>
          ))}
        </div>
      </div>
    );
  }

  if (page === 'bureau-budget') {
    return (
      <div className="space-y-6 animate-fade-slide">
        <PageHeader
          title="Aperçu Budget"
          subtitle="Synthèse financière partagée avec le Bureau exécutif."
          actions={
            <PrimaryButton onClick={() => onNavigate('vue-financiere', 'tresorier')}>
              Ouvrir l'Espace Trésorier
            </PrimaryButton>
          }
        />
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <SummaryCard
            variant="navy"
            title="Solde club"
            value="184 250 DZD"
            subtitle="Disponible après engagements"
          />
          <SummaryCard
            title="Recettes d'avril"
            value="128 500 DZD"
            subtitle="+18,2% vs mars"
          />
          <SummaryCard
            title="Dépenses d'avril"
            value="86 450 DZD"
            subtitle="72% du budget mensuel"
          />
        </div>
      </div>
    );
  }

  if (page === 'bureau-messages') {
    return (
      <div className="space-y-6 animate-fade-slide">
        <PageHeader
          title="Messages contact"
          subtitle="Messages reçus depuis le formulaire de contact du site public."
        />
        <div className="bg-white border border-[#E6D9C4] rounded-2xl shadow-card divide-y divide-[#E6D9C4]/60">
          {messages.map((msg) => (
            <div
              key={msg.id}
              onClick={() => onMarkMessageRead(msg.id)}
              className={`p-5 flex items-start justify-between gap-4 cursor-pointer hover:bg-[#FBF8F2] transition ${
                msg.unread ? 'bg-[#FFFDF8]' : ''
              }`}
            >
              <div className="flex items-start gap-3.5 min-w-0">
                <div className="w-9 h-9 rounded-xl bg-[#E6F2FA] text-[#4A9BD5] flex items-center justify-center shrink-0">
                  <Mail className="w-4 h-4" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-sm font-bold text-[#203F52]">{msg.sender}</span>
                    {msg.unread && <StatusBadge label="NOUVEAU" variant="yellow" />}
                  </div>
                  <div className="text-xs font-semibold text-[#203F52] mt-0.5">{msg.subject}</div>
                  <p className="text-xs text-[#6D818E] mt-0.5 truncate">{msg.preview}</p>
                </div>
              </div>
              <span className="text-[11px] text-[#7C8F9B] shrink-0">{msg.date}</span>
            </div>
          ))}
        </div>
      </div>
    );
  }

  return null;
};
