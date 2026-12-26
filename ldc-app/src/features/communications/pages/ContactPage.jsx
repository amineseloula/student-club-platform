import { useState } from "react";
import { CheckCircle2, Send } from "lucide-react";
import Spinner from "../../../shared/components/Spinner.jsx";
import { communicationsApi } from "../../../shared/api/communications.js";
import "../communications.css";

const EMPTY = {
  name: "",
  reply_address: "",
  subject: "",
  message: "",
  consent: false,
};

export default function ContactPage() {
  const [form, setForm] = useState(EMPTY);
  const [idemKey, setIdemKey] = useState(() => communicationsApi.newKey());
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState(null);
  const [receipt, setReceipt] = useState(null);

  const onSubmit = async (e) => {
    e.preventDefault();
    setError(null);
    if (!form.consent) {
      setError("Veuillez accepter le traitement de votre demande.");
      return;
    }
    setSubmitting(true);
    try {
      const res = await communicationsApi.submitContactInquiry({
        idempotency_key: idemKey,
        name: form.name.trim(),
        reply_address: form.reply_address.trim(),
        subject: form.subject.trim(),
        message: form.message.trim(),
        consent: true,
      });
      setReceipt(res);
      setForm(EMPTY);
      setIdemKey(communicationsApi.newKey());
    } catch (err) {
      setError(err.message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main className="comms-public-shell">
      <div className="page-head">
        <div>
          <h1>Contacter le club LDC</h1>
          <p>Envoyez une question à l’équipe autorisée. Aucune donnée interne n’est exposée.</p>
        </div>
      </div>

      <div className="card">
        <div className="card__body">
          {receipt ? (
            <div className="comms-form">
              <div className="comms-badges">
                <span className="comms-badge comms-badge--success">
                  <CheckCircle2 size={14} /> Demande enregistrée
                </span>
              </div>
              <p style={{ margin: 0 }}>
                Merci. Votre message a bien été enregistré sous la référence{" "}
                <code>{receipt.reference}</code>.
              </p>
              <p className="comms-muted" style={{ margin: 0 }}>
                Le traitement par l’équipe est effectué en interne (mode synthétique local : aucun e-mail externe envoyé).
              </p>
              <div>
                <button type="button" className="btn btn--ghost btn--sm" onClick={() => setReceipt(null)}>
                  Envoyer un autre message
                </button>
              </div>
            </div>
          ) : (
            <form className="comms-form" onSubmit={onSubmit}>
              {error && <p className="field__error" role="alert" style={{ margin: 0 }}>{error}</p>}
              <label>
                Nom complet
                <input
                  required
                  maxLength={120}
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                />
              </label>
              <label>
                Adresse e-mail de réponse
                <input
                  type="email"
                  required
                  maxLength={254}
                  value={form.reply_address}
                  onChange={(e) => setForm({ ...form, reply_address: e.target.value })}
                />
              </label>
              <label>
                Sujet
                <input
                  required
                  maxLength={200}
                  value={form.subject}
                  onChange={(e) => setForm({ ...form, subject: e.target.value })}
                />
              </label>
              <label>
                Message
                <textarea
                  required
                  maxLength={4000}
                  value={form.message}
                  onChange={(e) => setForm({ ...form, message: e.target.value })}
                />
              </label>
              <label className="comms-checkbox">
                <input
                  type="checkbox"
                  checked={form.consent}
                  onChange={(e) => setForm({ ...form, consent: e.target.checked })}
                />
                J’accepte que ces informations soient enregistrées pour répondre à ma demande.
              </label>
              <div className="comms-actions">
                <button type="submit" className="btn btn--primary" disabled={submitting}>
                  {submitting ? <Spinner inline /> : <><Send size={16} /> Envoyer</>}
                </button>
              </div>
            </form>
          )}
        </div>
      </div>
    </main>
  );
}
