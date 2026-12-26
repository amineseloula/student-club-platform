import { useCallback, useEffect, useState } from "react";
import { Archive, Copy, Lock, Paperclip, Pin, Plus, Send } from "lucide-react";
import Modal from "../../../shared/components/Modal.jsx";
import Spinner from "../../../shared/components/Spinner.jsx";
import { useToast } from "../../../shared/components/Toast.jsx";
import { communicationsApi } from "../../../shared/api/communications.js";
import { formatWhen } from "../../../shared/utils/format.js";
import "../communications.css";

const EMPTY_FORM = {
  editorial_title: "",
  pinned: false,
  language: "en",
  subject: "",
  message: "",
  criterion_kind: "public",
  roles: "",
  events: "",
  attachments: "",
};

const LOCALES = [
  { value: "en", label: "English" },
  { value: "fr", label: "Français" },
  { value: "ar", label: "العربية" },
];

export default function AnnouncementsPage({ publicOnly = false, canManage = false }) {
  const toast = useToast();
  const [tab, setTab] = useState("feed");
  const [locale, setLocale] = useState("en");
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [feed, setFeed] = useState({ items: [], nextBefore: null, nextId: null, loading: true, error: null });
  const [selected, setSelected] = useState(null);
  const [staffItems, setStaffItems] = useState({ items: [], loading: false, error: null });
  const [editorOpen, setEditorOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [form, setForm] = useState(EMPTY_FORM);
  const [scheduleFor, setScheduleFor] = useState("");
  const [scheduleTarget, setScheduleTarget] = useState(null);
  const [saving, setSaving] = useState(false);

  const loadFeed = useCallback(
    async (cursor = null) => {
      setFeed((s) => ({ ...s, loading: true, error: null }));
      try {
        const params = {
          locale,
          limit: 20,
          ...(publicOnly ? {} : { unread_only: unreadOnly }),
          ...(cursor ? { before: cursor.before, before_id: cursor.id } : {}),
        };
        const res = await communicationsApi.listAnnouncements(params);
        setFeed((s) => ({
          items: cursor ? [...s.items, ...(res.items ?? [])] : res.items ?? [],
          nextBefore: res.next_before ?? null,
          nextId: res.next_id ?? null,
          loading: false,
          error: null,
        }));
      } catch (error) {
        setFeed((s) => ({ ...s, loading: false, error }));
      }
    },
    [locale, publicOnly, unreadOnly]
  );

  const loadStaff = useCallback(async () => {
    if (!canManage) return;
    setStaffItems((s) => ({ ...s, loading: true, error: null }));
    try {
      const items = await communicationsApi.listStaffAnnouncements({ locale, limit: 50 });
      setStaffItems({ items: Array.isArray(items) ? items : [], loading: false, error: null });
    } catch (error) {
      setStaffItems({ items: [], loading: false, error });
    }
  }, [canManage, locale]);

  useEffect(() => {
    loadFeed();
  }, [loadFeed]);

  useEffect(() => {
    if (tab === "manage" && canManage) loadStaff();
  }, [tab, canManage, loadStaff]);

  const openDetail = async (item) => {
    try {
      const detail = await communicationsApi.getAnnouncement(item.edition_id, locale);
      setSelected(detail);
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const toggleRead = async (item) => {
    try {
      const next = !item.read;
      await communicationsApi.setAnnouncementRead(item.edition_id, next);
      setFeed((s) => ({
        ...s,
        items: s.items.map((x) => (x.edition_id === item.edition_id ? { ...x, read: next } : x)),
      }));
      if (selected?.edition_id === item.edition_id) setSelected({ ...selected, read: next });
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const verifyAttachment = async (editionId, assetId) => {
    try {
      const res = await communicationsApi.checkAttachment(editionId, assetId);
      toast(
        res.authorized
          ? `Pièce jointe autorisée (mode ${res.storage_mode}, aucun fichier réel exposé).`
          : "Accès refusé."
      );
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const openCreate = () => {
    setEditingId(null);
    setForm(EMPTY_FORM);
    setEditorOpen(true);
  };

  const openEdit = async (item) => {
    try {
      const detail = await communicationsApi.getStaffAnnouncement(item.edition_id);
      const tr = detail.translations?.[0] ?? { language: "en", subject: "", message: "" };
      const cr = detail.criteria?.[0] ?? { kind: "public", roles: [], events: [] };
      setEditingId(detail.edition_id);
      setForm({
        editorial_title: detail.editorial_title,
        pinned: Boolean(detail.pinned),
        language: tr.language,
        subject: tr.subject,
        message: tr.message,
        criterion_kind: cr.kind,
        roles: (cr.roles ?? []).join(", "),
        events: (cr.events ?? []).join(", "),
        attachments: (detail.attachments ?? []).join(", "),
      });
      setEditorOpen(true);
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const submitForm = async (e) => {
    e.preventDefault();
    setSaving(true);
    try {
      const criterion = { kind: form.criterion_kind };
      if (form.criterion_kind === "role") {
        criterion.roles = form.roles.split(",").map((v) => v.trim()).filter(Boolean);
      } else if (form.criterion_kind === "event_participants") {
        criterion.events = form.events.split(",").map((v) => v.trim()).filter(Boolean);
      }
      const attachments = form.attachments.split(",").map((v) => v.trim()).filter(Boolean);
      const payload = {
        editorial_title: form.editorial_title.trim(),
        pinned: form.pinned,
        translations: [{ language: form.language, subject: form.subject.trim(), message: form.message }],
        criteria: [criterion],
        attachments,
      };
      if (editingId) {
        await communicationsApi.reviseAnnouncement(editingId, payload);
        toast("Brouillon révisé (les éditions approuvées créent une nouvelle révision).");
      } else {
        await communicationsApi.createAnnouncement(payload);
        toast("Brouillon créé.");
      }
      setEditorOpen(false);
      loadStaff();
    } catch (err) {
      toast(err.message, "error");
    } finally {
      setSaving(false);
    }
  };

  const runStaffAction = async (fn, okMsg) => {
    try {
      await fn();
      toast(okMsg);
      loadStaff();
      loadFeed();
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const submitSchedule = async (e) => {
    e.preventDefault();
    if (!scheduleTarget || !scheduleFor) return;
    setSaving(true);
    try {
      await communicationsApi.scheduleAnnouncement(scheduleTarget, new Date(scheduleFor).toISOString());
      toast("Publication planifiée avec approbation.");
      setScheduleTarget(null);
      setScheduleFor("");
      loadStaff();
    } catch (err) {
      toast(err.message, "error");
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className={publicOnly ? "comms-public-shell" : ""}>
      <div className="page-head">
        <div>
          <h1>Annonces</h1>
          <p>
            {publicOnly
              ? "Annonces publiques autorisées du club."
              : "Fil d’annonces autorisé, états de lecture personnels et gestion éditoriale."}
          </p>
        </div>
        <div className="comms-actions">
          <select value={locale} onChange={(e) => setLocale(e.target.value)} aria-label="Langue">
            {LOCALES.map((l) => (
              <option key={l.value} value={l.value}>{l.label}</option>
            ))}
          </select>
          {canManage && (
            <button type="button" className="btn btn--primary btn--sm" onClick={openCreate}>
              <Plus size={16} /> Nouveau brouillon
            </button>
          )}
        </div>
      </div>

      {canManage && (
        <div className="comms-tabs" role="tablist">
          <button
            type="button"
            role="tab"
            aria-selected={tab === "feed"}
            className={`comms-tab ${tab === "feed" ? "is-active" : ""}`}
            onClick={() => setTab("feed")}
          >
            Fil autorisé
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={tab === "manage"}
            className={`comms-tab ${tab === "manage" ? "is-active" : ""}`}
            onClick={() => setTab("manage")}
          >
            Gestion & publication
          </button>
        </div>
      )}

      {tab === "feed" && (
        <div className="card">
          {!publicOnly && (
            <div className="card__body" style={{ paddingBottom: 0 }}>
              <label className="comms-checkbox" style={{ display: "inline-flex", fontSize: 13 }}>
                <input
                  type="checkbox"
                  checked={unreadOnly}
                  onChange={(e) => setUnreadOnly(e.target.checked)}
                />
                Non lues uniquement
              </label>
            </div>
          )}
          {feed.error ? (
            <div className="card__body empty">
              <p>{feed.error.message}</p>
              <button type="button" className="btn btn--ghost btn--sm" onClick={() => loadFeed()}>
                Réessayer
              </button>
            </div>
          ) : feed.loading && feed.items.length === 0 ? (
            <div className="card__body"><Spinner /></div>
          ) : feed.items.length === 0 ? (
            <div className="card__body empty"><p>Aucune annonce disponible pour votre accès actuel.</p></div>
          ) : (
            <ul className="comms-list">
              {feed.items.map((item) => (
                <li
                  key={item.edition_id}
                  className={`comms-item ${!publicOnly && item.read === false ? "comms-item--unread" : ""}`}
                  dir={item.content?.direction ?? "ltr"}
                >
                  <div className="comms-item__head">
                    <strong>{item.content?.subject ?? "Annonce"}</strong>
                    <div className="comms-badges">
                      {item.pinned && <span className="comms-badge comms-badge--info"><Pin size={12} /> Épinglée</span>}
                      <span className={`comms-badge ${item.is_public ? "comms-badge--public" : "comms-badge--restricted"}`}>
                        {item.is_public ? "Publique" : <><Lock size={12} /> Restreinte</>}
                      </span>
                      {item.content?.language && <span className="comms-badge">{item.content.language.toUpperCase()}</span>}
                    </div>
                  </div>
                  <p style={{ margin: 0 }}>{item.content?.message}</p>
                  <div className="comms-item__head">
                    <span className="comms-muted">
                      {item.published_at ? formatWhen(item.published_at) : "Date indisponible"}
                    </span>
                    <div className="comms-actions">
                      <button type="button" className="btn btn--ghost btn--sm" onClick={() => openDetail(item)}>
                        Détails
                      </button>
                      {!publicOnly && (
                        <button type="button" className="btn btn--ghost btn--sm" onClick={() => toggleRead(item)}>
                          {item.read ? "Marquer non lue" : "Marquer lue"}
                        </button>
                      )}
                    </div>
                  </div>
                </li>
              ))}
            </ul>
          )}
          {feed.nextBefore && (
            <div className="card__body" style={{ textAlign: "center" }}>
              <button
                type="button"
                className="btn btn--ghost btn--sm"
                disabled={feed.loading}
                onClick={() => loadFeed({ before: feed.nextBefore, id: feed.nextId })}
              >
                Charger plus
              </button>
            </div>
          )}
        </div>
      )}

      {tab === "manage" && canManage && (
        <div className="card">
          {staffItems.error ? (
            <div className="card__body empty">
              <p>{staffItems.error.message}</p>
              <button type="button" className="btn btn--ghost btn--sm" onClick={loadStaff}>Réessayer</button>
            </div>
          ) : staffItems.loading ? (
            <div className="card__body"><Spinner /></div>
          ) : staffItems.items.length === 0 ? (
            <div className="card__body empty"><p>Aucun brouillon ou édition enregistrée.</p></div>
          ) : (
            <ul className="comms-list">
              {staffItems.items.map((item) => (
                <li key={item.edition_id} className="comms-item">
                  <div className="comms-item__head">
                    <strong>{item.editorial_title}</strong>
                    <div className="comms-badges">
                      <span className="comms-badge">{item.release_stage}</span>
                      <span className={`comms-badge ${item.is_public ? "comms-badge--public" : "comms-badge--restricted"}`}>
                        {item.is_public ? "Publique" : "Restreinte"}
                      </span>
                      <span className="comms-badge">{item.recipient_count} destinataire(s)</span>
                    </div>
                  </div>
                  {item.content && <p className="comms-muted" style={{ margin: 0 }}>{item.content.subject}</p>}
                  <div className="comms-actions">
                    <button type="button" className="btn btn--ghost btn--sm" onClick={() => openEdit(item)}>
                      Réviser
                    </button>
                    <button
                      type="button"
                      className="btn btn--ghost btn--sm"
                      onClick={() => runStaffAction(() => communicationsApi.copyAnnouncement(item.edition_id), "Annonce copiée.")}
                    >
                      <Copy size={14} /> Copier
                    </button>
                    {(item.release_stage === "draft" || item.release_stage === "scheduled") && (
                      <>
                        <button
                          type="button"
                          className="btn btn--ghost btn--sm"
                          onClick={() => setScheduleTarget(item.edition_id)}
                        >
                          Planifier
                        </button>
                        <button
                          type="button"
                          className="btn btn--primary btn--sm"
                          onClick={() => runStaffAction(() => communicationsApi.publishAnnouncement(item.edition_id), "Annonce publiée.")}
                        >
                          <Send size={14} /> Publier
                        </button>
                      </>
                    )}
                    {(item.release_stage === "draft" || item.release_stage === "published") && (
                      <button
                        type="button"
                        className="btn btn--ghost btn--sm"
                        onClick={() =>
                          runStaffAction(
                            () => communicationsApi.pinAnnouncement(item.edition_id, !item.pinned),
                            item.pinned ? "Désépinglée." : "Épinglée."
                          )
                        }
                      >
                        <Pin size={14} /> {item.pinned ? "Désépingler" : "Épingler"}
                      </button>
                    )}
                    {item.release_stage !== "archived" && (
                      <button
                        type="button"
                        className="btn btn--ghost btn--sm"
                        onClick={() => runStaffAction(() => communicationsApi.archiveAnnouncement(item.edition_id), "Annonce archivée.")}
                      >
                        <Archive size={14} /> Archiver
                      </button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}

      <Modal
        open={Boolean(selected)}
        title={selected?.content?.subject ?? "Annonce"}
        onClose={() => setSelected(null)}
      >
        {selected && (
          <div className="comms-form" dir={selected.content?.direction ?? "ltr"}>
            <p style={{ margin: 0, whiteSpace: "pre-wrap" }}>{selected.content?.message}</p>
            {selected.attachments?.length > 0 && (
              <div>
                <strong>Pièces jointes (revalidées à chaque accès)</strong>
                <div className="comms-actions" style={{ marginTop: 6 }}>
                  {selected.attachments.map((assetId) => (
                    <button
                      key={assetId}
                      type="button"
                      className="btn btn--ghost btn--sm"
                      onClick={() => verifyAttachment(selected.edition_id, assetId)}
                    >
                      <Paperclip size={14} /> Vérifier {assetId.slice(0, 8)}
                    </button>
                  ))}
                </div>
              </div>
            )}
            <p className="comms-note" style={{ margin: 0 }}>
              Mode synthétique : les fichiers réels et envois d’e-mails externes restent désactivés.
            </p>
          </div>
        )}
      </Modal>

      <Modal
        open={editorOpen}
        title={editingId ? "Réviser l’annonce" : "Nouveau brouillon d’annonce"}
        onClose={() => setEditorOpen(false)}
      >
        <form className="comms-form" onSubmit={submitForm}>
          <label>
            Titre éditorial interne
            <input
              required
              value={form.editorial_title}
              onChange={(e) => setForm({ ...form, editorial_title: e.target.value })}
            />
          </label>
          <label>
            Langue
            <select value={form.language} onChange={(e) => setForm({ ...form, language: e.target.value })}>
              {LOCALES.map((l) => <option key={l.value} value={l.value}>{l.label}</option>)}
            </select>
          </label>
          <label>
            Objet
            <input
              required
              dir={form.language === "ar" ? "rtl" : "ltr"}
              value={form.subject}
              onChange={(e) => setForm({ ...form, subject: e.target.value })}
            />
          </label>
          <label>
            Message
            <textarea
              required
              dir={form.language === "ar" ? "rtl" : "ltr"}
              value={form.message}
              onChange={(e) => setForm({ ...form, message: e.target.value })}
            />
          </label>
          <label>
            Audience cible
            <select
              value={form.criterion_kind}
              onChange={(e) => setForm({ ...form, criterion_kind: e.target.value })}
            >
              <option value="public">Publique (contenu public uniquement)</option>
              <option value="verified_student">Étudiants vérifiés</option>
              <option value="active_member">Membres actifs</option>
              <option value="role">Rôles sélectionnés</option>
              <option value="event_participants">Participants confirmés à un événement</option>
            </select>
          </label>
          {form.criterion_kind === "role" && (
            <label>
              Rôles (séparés par des virgules)
              <input value={form.roles} onChange={(e) => setForm({ ...form, roles: e.target.value })} placeholder="editor, treasurer" />
            </label>
          )}
          {form.criterion_kind === "event_participants" && (
            <label>
              IDs d’événements (UUID séparés par des virgules)
              <input value={form.events} onChange={(e) => setForm({ ...form, events: e.target.value })} />
            </label>
          )}
          <label>
            Références de pièces jointes (UUID optionnels, séparés par des virgules)
            <input value={form.attachments} onChange={(e) => setForm({ ...form, attachments: e.target.value })} />
          </label>
          <label className="comms-checkbox">
            <input
              type="checkbox"
              checked={form.pinned}
              onChange={(e) => setForm({ ...form, pinned: e.target.checked })}
            />
            Épingler l’annonce
          </label>
          <div className="comms-actions">
            <button type="submit" className="btn btn--primary btn--sm" disabled={saving}>
              {saving ? <Spinner inline /> : "Enregistrer"}
            </button>
            <button type="button" className="btn btn--ghost btn--sm" onClick={() => setEditorOpen(false)}>
              Annuler
            </button>
          </div>
        </form>
      </Modal>

      <Modal
        open={Boolean(scheduleTarget)}
        title="Planifier la publication"
        onClose={() => setScheduleTarget(null)}
      >
        <form className="comms-form" onSubmit={submitSchedule}>
          <label>
            Date et heure de publication (heure locale, convertie en UTC)
            <input
              type="datetime-local"
              required
              value={scheduleFor}
              onChange={(e) => setScheduleFor(e.target.value)}
            />
          </label>
          <p className="comms-note" style={{ margin: 0 }}>
            Toute révision ultérieure invalide l’approbation et les tâches planifiées obsolètes.
          </p>
          <div className="comms-actions">
            <button type="submit" className="btn btn--primary btn--sm" disabled={saving}>
              {saving ? <Spinner inline /> : "Approuver et planifier"}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
