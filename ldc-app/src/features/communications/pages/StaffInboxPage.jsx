import { useCallback, useEffect, useState } from "react";
import { AlertTriangle, Check, Send } from "lucide-react";
import Spinner from "../../../shared/components/Spinner.jsx";
import { useToast } from "../../../shared/components/Toast.jsx";
import { communicationsApi } from "../../../shared/api/communications.js";
import { formatWhen } from "../../../shared/utils/format.js";
import "../communications.css";

const STAGES = ["open", "in_progress", "awaiting_reply", "resolved", "closed"];

export default function StaffInboxPage() {
  const toast = useToast();
  const [stageFilter, setStageFilter] = useState("");
  const [list, setList] = useState({ items: [], loading: true, error: null });
  const [selected, setSelected] = useState(null);
  const [reply, setReply] = useState("");
  const [sending, setSending] = useState(false);
  const [manual, setManual] = useState({ items: [], loading: false, error: null });
  const [tab, setTab] = useState("inbox");
  const [attachTarget, setAttachTarget] = useState({});

  const loadList = useCallback(async () => {
    setList((s) => ({ ...s, loading: true, error: null }));
    try {
      const res = await communicationsApi.listConversations({
        limit: 30,
        ...(stageFilter ? { stage: stageFilter } : {}),
      });
      setList({ items: res.items ?? [], loading: false, error: null });
    } catch (error) {
      setList({ items: [], loading: false, error });
    }
  }, [stageFilter]);

  const loadManual = useCallback(async () => {
    setManual((s) => ({ ...s, loading: true, error: null }));
    try {
      const items = await communicationsApi.listManualReviews();
      setManual({ items: Array.isArray(items) ? items : [], loading: false, error: null });
    } catch (error) {
      setManual({ items: [], loading: false, error });
    }
  }, []);

  useEffect(() => {
    if (tab === "inbox") loadList();
    else loadManual();
  }, [tab, loadList, loadManual]);

  const openThread = async (conversationId) => {
    try {
      const detail = await communicationsApi.getConversation(conversationId);
      setSelected(detail);
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const markRead = async () => {
    if (!selected?.items?.length) return;
    const latest = selected.items[selected.items.length - 1];
    try {
      await communicationsApi.markConversationRead(selected.conversation_id, latest.item_id);
      toast("Progression de lecture enregistrée.");
      loadList();
      openThread(selected.conversation_id);
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const changeStatus = async (nextStage) => {
    if (!selected) return;
    try {
      await communicationsApi.updateConversationStatus(
        selected.conversation_id,
        nextStage,
        selected.handling_stage
      );
      toast("Statut mis à jour.");
      loadList();
      openThread(selected.conversation_id);
    } catch (e) {
      toast(e.message, "error");
    }
  };

  const sendReply = async (e) => {
    e.preventDefault();
    if (!selected || !reply.trim()) return;
    setSending(true);
    try {
      await communicationsApi.replyConversation(
        selected.conversation_id,
        reply.trim(),
        selected.handling_stage
      );
      setReply("");
      toast("Réponse mise en file (mode synthétique, aucun e-mail réel envoyé).");
      loadList();
      openThread(selected.conversation_id);
    } catch (err) {
      toast(err.message, "error");
    } finally {
      setSending(false);
    }
  };

  const resolveReview = async (attemptId, resolution) => {
    const target = attachTarget[attemptId] ?? {};
    try {
      await communicationsApi.resolveManualReview(
        attemptId,
        resolution === "dismiss"
          ? { resolution: "dismiss" }
          : {
              resolution: "attach",
              conversation_id: target.conversationId,
              message: target.message,
            }
      );
      toast(resolution === "dismiss" ? "Correspondance ignorée." : "Message rattaché manuellement.");
      loadManual();
    } catch (e) {
      toast(e.message, "error");
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Messages contact</h1>
          <p>Boîte partagée avec progression de lecture individuelle par membre du bureau.</p>
        </div>
        {tab === "inbox" && (
          <select value={stageFilter} onChange={(e) => setStageFilter(e.target.value)} aria-label="Filtrer par statut">
            <option value="">Tous les statuts</option>
            {STAGES.map((s) => <option key={s} value={s}>{s}</option>)}
          </select>
        )}
      </div>

      <div className="comms-tabs" role="tablist">
        <button
          type="button"
          role="tab"
          aria-selected={tab === "inbox"}
          className={`comms-tab ${tab === "inbox" ? "is-active" : ""}`}
          onClick={() => setTab("inbox")}
        >
          Conversations
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === "manual"}
          className={`comms-tab ${tab === "manual" ? "is-active" : ""}`}
          onClick={() => setTab("manual")}
        >
          <AlertTriangle size={14} /> Revue manuelle
        </button>
      </div>

      {tab === "inbox" && (
        <div className="comms-split">
          <div className="card">
            {list.error ? (
              <div className="card__body empty">
                <p>{list.error.message}</p>
                <button type="button" className="btn btn--ghost btn--sm" onClick={loadList}>Réessayer</button>
              </div>
            ) : list.loading ? (
              <div className="card__body"><Spinner /></div>
            ) : list.items.length === 0 ? (
              <div className="card__body empty"><p>Aucune conversation.</p></div>
            ) : (
              <ul className="comms-list">
                {list.items.map((c) => (
                  <li
                    key={c.conversation_id}
                    className={`comms-item ${c.my_unread_count > 0 ? "comms-item--unread" : ""} ${selected?.conversation_id === c.conversation_id ? "comms-item--selected" : ""}`}
                    onClick={() => openThread(c.conversation_id)}
                    style={{ cursor: "pointer" }}
                  >
                    <div className="comms-item__head">
                      <strong>{c.subject}</strong>
                      <span className="comms-badge">{c.handling_stage}</span>
                    </div>
                    <div className="comms-item__head">
                      <span className="comms-muted">{c.contact_name}</span>
                      {c.my_unread_count > 0 && (
                        <span className="comms-badge comms-badge--info">{c.my_unread_count} non lu(s)</span>
                      )}
                    </div>
                  </li>
                ))}
              </ul>
            )}
          </div>

          <div className="card">
            <div className="card__body">
              {!selected ? (
                <div className="empty"><p>Sélectionnez une conversation pour consulter l’historique.</p></div>
              ) : (
                <div className="comms-thread">
                  <div className="comms-item__head">
                    <div>
                      <h2 style={{ margin: 0 }}>{selected.subject}</h2>
                      <p className="comms-muted" style={{ margin: 0 }}>
                        {selected.contact_name} · {selected.reply_address}
                      </p>
                    </div>
                    <div className="comms-actions">
                      <select
                        value={selected.handling_stage}
                        onChange={(e) => changeStatus(e.target.value)}
                        aria-label="Statut de la conversation"
                      >
                        {STAGES.map((s) => <option key={s} value={s}>{s}</option>)}
                      </select>
                      <button type="button" className="btn btn--ghost btn--sm" onClick={markRead}>
                        <Check size={14} /> Marquer lu
                      </button>
                    </div>
                  </div>

                  {selected.items.map((item) => (
                    <div
                      key={item.item_id}
                      className={`comms-msg ${item.direction === "outbound" ? "comms-msg--outbound" : ""}`}
                    >
                      <div className="comms-item__head">
                        <span className="comms-badge">
                          #{item.message_order} · {item.direction === "outbound" ? "Sortant" : "Entrant"}
                        </span>
                        <span className="comms-muted">{formatWhen(item.recorded_at)}</span>
                      </div>
                      <p style={{ margin: "8px 0 0", whiteSpace: "pre-wrap" }}>{item.message}</p>
                      {item.attempts?.length > 0 && (
                        <div className="comms-badges" style={{ marginTop: 8 }}>
                          {item.attempts.map((a) => (
                            <span key={a.attempt_id} className="comms-badge comms-badge--info">
                              {a.outcome}
                            </span>
                          ))}
                        </div>
                      )}
                    </div>
                  ))}

                  <form className="comms-form" onSubmit={sendReply}>
                    <label>
                      Nouvelle réponse (mise en file synthétique)
                      <textarea
                        required
                        maxLength={4000}
                        value={reply}
                        onChange={(e) => setReply(e.target.value)}
                      />
                    </label>
                    <p className="comms-note" style={{ margin: 0 }}>
                      Aucun e-mail externe réel n’est envoyé (Q24/Q44 en attente). Les tentatives sont conservées en mode synthétique.
                    </p>
                    <div className="comms-actions">
                      <button type="submit" className="btn btn--primary btn--sm" disabled={sending}>
                        {sending ? <Spinner inline /> : <><Send size={14} /> Envoyer la réponse</>}
                      </button>
                    </div>
                  </form>
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {tab === "manual" && (
        <div className="card">
          <div className="card__body">
            {manual.error ? (
              <div className="empty"><p>{manual.error.message}</p></div>
            ) : manual.loading ? (
              <Spinner />
            ) : manual.items.length === 0 ? (
              <div className="empty"><p>Aucune correspondance ambiguë en attente de revue manuelle.</p></div>
            ) : (
              <ul className="comms-list">
                {manual.items.map((item) => {
                  const target = attachTarget[item.attempt_id] ?? { conversationId: "", message: "" };
                  return (
                    <li key={item.attempt_id} className="comms-item">
                      <div className="comms-item__head">
                        <strong>{item.external_message_ref}</strong>
                        <span className="comms-badge comms-badge--warning">{item.outcome}</span>
                      </div>
                      <p className="comms-muted" style={{ margin: 0 }}>
                        {item.provider_namespace} · {item.correlation_evidence} · {formatWhen(item.attempt_time)}
                      </p>
                      <div className="comms-form">
                        <input
                          placeholder="UUID de conversation cible"
                          value={target.conversationId}
                          onChange={(e) =>
                            setAttachTarget({
                              ...attachTarget,
                              [item.attempt_id]: { ...target, conversationId: e.target.value },
                            })
                          }
                        />
                        <input
                          placeholder="Message vérifié à rattacher"
                          value={target.message}
                          onChange={(e) =>
                            setAttachTarget({
                              ...attachTarget,
                              [item.attempt_id]: { ...target, message: e.target.value },
                            })
                          }
                        />
                        <div className="comms-actions">
                          <button
                            type="button"
                            className="btn btn--primary btn--sm"
                            onClick={() => resolveReview(item.attempt_id, "attach")}
                          >
                            Rattacher manuellement
                          </button>
                          <button
                            type="button"
                            className="btn btn--ghost btn--sm"
                            onClick={() => resolveReview(item.attempt_id, "dismiss")}
                          >
                            Ignorer
                          </button>
                        </div>
                      </div>
                    </li>
                  );
                })}
              </ul>
            )}
          </div>
        </div>
      )}
    </>
  );
}
