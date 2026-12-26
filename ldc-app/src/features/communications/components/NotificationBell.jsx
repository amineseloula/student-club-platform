import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { Bell, CheckCheck } from "lucide-react";
import { communicationsApi } from "../../../shared/api/communications.js";
import { formatWhen } from "../../../shared/utils/format.js";
import "../communications.css";

export default function NotificationBell({ open, onToggle, onClose, containerRef }) {
  const [state, setState] = useState({ items: [], unreadCount: 0, loading: false, error: null });

  const refresh = useCallback(async () => {
    setState((s) => ({ ...s, loading: true, error: null }));
    try {
      const res = await communicationsApi.listNotifications({ limit: 5 });
      setState({
        items: res.items ?? [],
        unreadCount: res.unread_count ?? 0,
        loading: false,
        error: null,
      });
    } catch (error) {
      setState((s) => ({ ...s, loading: false, error }));
    }
  }, []);

  useEffect(() => {
    refresh();
  }, [refresh]);

  useEffect(() => {
    if (open) refresh();
  }, [open, refresh]);

  const markRead = async (note) => {
    try {
      await communicationsApi.setNotificationRead(note.notification_id, !note.read);
      refresh();
    } catch {
      refresh();
    }
  };

  const markAll = async () => {
    try {
      await communicationsApi.markAllNotificationsRead();
      refresh();
    } catch {
      refresh();
    }
  };

  return (
    <div className="notification-menu comms-bell-wrap" ref={containerRef}>
      <button
        type="button"
        className="bell"
        aria-label={`Notifications (${state.unreadCount} non lues)`}
        aria-haspopup="dialog"
        aria-expanded={open}
        onClick={onToggle}
      >
        <Bell size={20} />
        {state.unreadCount > 0 && (
          <span className="comms-bell-count" aria-hidden="true">
            {state.unreadCount > 99 ? "99+" : state.unreadCount}
          </span>
        )}
      </button>
      {open && (
        <section className="notification-menu__panel" role="dialog" aria-label="Notifications" style={{ width: 320 }}>
          <div className="comms-item__head">
            <strong>Notifications</strong>
            {state.unreadCount > 0 && (
              <button type="button" className="btn btn--text btn--sm" onClick={markAll}>
                <CheckCheck size={14} /> Tout lire
              </button>
            )}
          </div>
          {state.error ? (
            <p className="comms-muted" style={{ margin: "8px 0" }}>
              Service indisponible : {state.error.message}
            </p>
          ) : state.loading && state.items.length === 0 ? (
            <p className="comms-muted" style={{ margin: "8px 0" }}>Chargement…</p>
          ) : state.items.length === 0 ? (
            <p style={{ margin: "8px 0" }}>Aucune notification.</p>
          ) : (
            <ul className="comms-list" style={{ margin: "8px 0" }}>
              {state.items.map((n) => (
                <li
                  key={n.notification_id}
                  className={`comms-item ${!n.read ? "comms-item--unread" : ""}`}
                  style={{ padding: "8px 6px" }}
                  dir={n.content?.direction ?? "ltr"}
                >
                  <div className="comms-item__head">
                    <span style={{ fontSize: 13 }}>{n.content?.text}</span>
                  </div>
                  <div className="comms-item__head">
                    <small className="comms-muted">{formatWhen(n.created_at)}</small>
                    <button type="button" className="btn btn--text" style={{ fontSize: 12 }} onClick={() => markRead(n)}>
                      {n.read ? "Non lue" : "Lue"}
                    </button>
                  </div>
                </li>
              ))}
            </ul>
          )}
          <div className="comms-actions" style={{ justifyContent: "space-between", marginTop: 8 }}>
            <Link to="/dashboard/notifications" onClick={onClose} style={{ fontSize: 13 }}>
              Tout voir
            </Link>
            <Link to="/dashboard/preferences" onClick={onClose} style={{ fontSize: 13 }}>
              Préférences
            </Link>
          </div>
        </section>
      )}
    </div>
  );
}
