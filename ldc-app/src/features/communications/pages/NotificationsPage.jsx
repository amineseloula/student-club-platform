import { useCallback, useEffect, useState } from "react";
import { CheckCheck, Lock } from "lucide-react";
import Spinner from "../../../shared/components/Spinner.jsx";
import { useToast } from "../../../shared/components/Toast.jsx";
import { communicationsApi } from "../../../shared/api/communications.js";
import { formatWhen } from "../../../shared/utils/format.js";
import "../communications.css";

export default function NotificationsPage({ initialTab = "history" }) {
  const toast = useToast();
  const [tab, setTab] = useState(initialTab);
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [inbox, setInbox] = useState({
    items: [],
    unreadCount: 0,
    nextBefore: null,
    nextId: null,
    loading: true,
    error: null,
  });
  const [prefs, setPrefs] = useState({ items: [], loading: true, error: null, saving: false });

  useEffect(() => {
    setTab(initialTab);
  }, [initialTab]);

  const loadInbox = useCallback(
    async (cursor = null) => {
      setInbox((s) => ({ ...s, loading: true, error: null }));
      try {
        const res = await communicationsApi.listNotifications({
          limit: 20,
          unread_only: unreadOnly,
          ...(cursor ? { before: cursor.before, before_id: cursor.id } : {}),
        });
        setInbox((s) => ({
          items: cursor ? [...s.items, ...(res.items ?? [])] : res.items ?? [],
          unreadCount: res.unread_count ?? 0,
          nextBefore: res.next_before ?? null,
          nextId: res.next_id ?? null,
          loading: false,
          error: null,
        }));
      } catch (error) {
        setInbox((s) => ({ ...s, loading: false, error }));
      }
    },
    [unreadOnly]
  );

  const loadPrefs = useCallback(async () => {
    setPrefs((s) => ({ ...s, loading: true, error: null }));
    try {
      const items = await communicationsApi.getPreferences();
      setPrefs({ items: Array.isArray(items) ? items : [], loading: false, error: null, saving: false });
    } catch (error) {
      setPrefs({ items: [], loading: false, error, saving: false });
    }
  }, []);

  useEffect(() => {
    if (tab === "history") loadInbox();
    else loadPrefs();
  }, [tab, loadInbox, loadPrefs]);

  const toggleRead = async (note) => {
    try {
      const next = !note.read;
      const res = await communicationsApi.setNotificationRead(note.notification_id, next);
      setInbox((s) => ({
        ...s,
        unreadCount: res.unread_count,
        items: s.items.map((x) => (x.notification_id === note.notification_id ? { ...x, read: next } : x)),
      }));
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const markAllRead = async () => {
    try {
      await communicationsApi.markAllNotificationsRead();
      toast("Toutes les notifications ont été marquées comme lues.");
      loadInbox();
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const togglePref = async (entry) => {
    if (entry.essential) return;
    setPrefs((s) => ({ ...s, saving: true }));
    try {
      const updated = await communicationsApi.putPreferences([
        {
          template_edition_id: entry.template_edition_id,
          channel: entry.channel,
          enabled: !entry.enabled,
          expected_updated_at: entry.updated_at ?? null,
        },
      ]);
      setPrefs({ items: Array.isArray(updated) ? updated : [], loading: false, error: null, saving: false });
      toast("Préférence enregistrée.");
    } catch (e) {
      setPrefs((s) => ({ ...s, saving: false }));
      toast(e.message, "error");
      loadPrefs();
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Notifications & préférences</h1>
          <p>Historique personnel et gestion des canaux optionnels.</p>
        </div>
        {tab === "history" && (
          <button
            type="button"
            className="btn btn--ghost btn--sm"
            disabled={!inbox.unreadCount}
            onClick={markAllRead}
          >
            <CheckCheck size={16} /> Tout marquer lu ({inbox.unreadCount})
          </button>
        )}
      </div>

      <div className="comms-tabs" role="tablist">
        <button
          type="button"
          role="tab"
          aria-selected={tab === "history"}
          className={`comms-tab ${tab === "history" ? "is-active" : ""}`}
          onClick={() => setTab("history")}
        >
          Historique ({inbox.unreadCount})
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === "preferences"}
          className={`comms-tab ${tab === "preferences" ? "is-active" : ""}`}
          onClick={() => setTab("preferences")}
        >
          Préférences
        </button>
      </div>

      {tab === "history" && (
        <div className="card">
          <div className="card__body" style={{ paddingBottom: 0 }}>
            <label className="comms-checkbox" style={{ display: "inline-flex", fontSize: 13 }}>
              <input type="checkbox" checked={unreadOnly} onChange={(e) => setUnreadOnly(e.target.checked)} />
              Non lues uniquement
            </label>
          </div>
          {inbox.error ? (
            <div className="card__body empty">
              <p>{inbox.error.message}</p>
              <button type="button" className="btn btn--ghost btn--sm" onClick={() => loadInbox()}>Réessayer</button>
            </div>
          ) : inbox.loading && inbox.items.length === 0 ? (
            <div className="card__body"><Spinner /></div>
          ) : inbox.items.length === 0 ? (
            <div className="card__body empty"><p>Aucune notification à afficher.</p></div>
          ) : (
            <ul className="comms-list">
              {inbox.items.map((note) => (
                <li
                  key={note.notification_id}
                  className={`comms-item ${!note.read ? "comms-item--unread" : ""}`}
                  dir={note.content?.direction ?? "ltr"}
                >
                  <div className="comms-item__head">
                    <strong>{note.content?.text}</strong>
                    <div className="comms-badges">
                      <span className={`comms-badge ${note.essential ? "comms-badge--warning" : "comms-badge--info"}`}>
                        {note.essential ? "Essentielle" : "Optionnelle"}
                      </span>
                      <span className="comms-badge">{note.outcome_description}</span>
                    </div>
                  </div>
                  <div className="comms-item__head">
                    <span className="comms-muted">
                      {formatWhen(note.created_at)}
                      {note.deliveries?.length > 0 && ` · ${note.deliveries.map((d) => `${d.channel}: ${d.outcome}`).join(", ")}`}
                    </span>
                    <button type="button" className="btn btn--ghost btn--sm" onClick={() => toggleRead(note)}>
                      {note.read ? "Marquer non lue" : "Marquer lue"}
                    </button>
                  </div>
                </li>
              ))}
            </ul>
          )}
          {inbox.nextBefore && (
            <div className="card__body" style={{ textAlign: "center" }}>
              <button
                type="button"
                className="btn btn--ghost btn--sm"
                onClick={() => loadInbox({ before: inbox.nextBefore, id: inbox.nextId })}
              >
                Charger plus
              </button>
            </div>
          )}
        </div>
      )}

      {tab === "preferences" && (
        <div className="card">
          <div className="card__body">
            <p className="comms-note" style={{ marginTop: 0 }}>
              Les notifications essentielles (compte, vérification, inscriptions) sont protégées côté serveur et ne peuvent pas être désactivées. Les envois d’e-mails restent en capture synthétique locale.
            </p>
            {prefs.error ? (
              <div className="empty">
                <p>{prefs.error.message}</p>
                <button type="button" className="btn btn--ghost btn--sm" onClick={loadPrefs}>Réessayer</button>
              </div>
            ) : prefs.loading ? (
              <Spinner />
            ) : prefs.items.length === 0 ? (
              <div className="empty"><p>Aucun modèle de notification actif.</p></div>
            ) : (
              <ul className="comms-list">
                {prefs.items.map((entry) => (
                  <li key={`${entry.template_edition_id}-${entry.channel}`} className="comms-item">
                    <div className="comms-item__head">
                      <div>
                        <strong>{entry.purpose}</strong>
                        <p className="comms-muted" style={{ margin: 0 }}>
                          Canal : {entry.channel} · {entry.wording_guidance}
                        </p>
                      </div>
                      {entry.essential ? (
                        <span className="comms-badge comms-badge--warning">
                          <Lock size={12} /> Obligatoire
                        </span>
                      ) : (
                        <label className="comms-checkbox">
                          <input
                            type="checkbox"
                            checked={entry.enabled}
                            disabled={prefs.saving}
                            onChange={() => togglePref(entry)}
                          />
                          {entry.enabled ? "Activée" : "Désactivée"}
                        </label>
                      )}
                    </div>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </div>
      )}
    </>
  );
}
