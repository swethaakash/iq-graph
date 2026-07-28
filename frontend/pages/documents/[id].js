import { useEffect, useState } from "react";
import { useRouter } from "next/router";
import Link from "next/link";
import { getDocument, askQuestion } from "../../lib/api";

function scoreClass(score) {
  if (score >= 85) return "score-good";
  if (score >= 60) return "score-mid";
  return "score-bad";
}

export default function DocumentDetail() {
  const router = useRouter();
  const { id } = router.query;
  const [doc, setDoc] = useState(null);
  const [error, setError] = useState(null);
  const [question, setQuestion] = useState("");
  const [answer, setAnswer] = useState(null);
  const [asking, setAsking] = useState(false);

  useEffect(() => {
    if (!id) return;
    getDocument(id).then(setDoc).catch((e) => setError(e.message));
  }, [id]);

  async function handleAsk(e) {
    e.preventDefault();
    if (!question.trim()) return;
    setAsking(true);
    try {
      const result = await askQuestion(id, question);
      setAnswer(result.answer);
    } finally {
      setAsking(false);
    }
  }

  if (error) return <div className="page"><p style={{ color: "#dc2626" }}>{error}</p></div>;
  if (!doc) return <div className="page">Loading...</div>;

  return (
    <div className="page">
      <div className="header">
        <h1>{doc.name}</h1>
        <Link href="/">&larr; All documents</Link>
      </div>

      <div className="card" style={{ display: "flex", alignItems: "center", gap: 20 }}>
        <div className={`score-badge ${scoreClass(doc.quality_score)}`}>{doc.quality_score}</div>
        <div>
          <div style={{ fontWeight: 700 }}>Information Quality Score</div>
          <div style={{ color: "#6b7280", fontSize: 13 }}>
            {doc.quality_issues?.length || 0} issue(s) found across {doc.tags?.length || 0} extracted tags
          </div>
        </div>
      </div>

      <div className="card">
        <h3 style={{ marginTop: 0 }}>Extracted tags</h3>
        {(doc.tags || []).map((t) => (
          <span key={t.tag_value} className={`node-pill node-${t.tag_type}`}>
            {t.tag_value} <small style={{ color: "#6b7280" }}>({t.tag_type})</small>
          </span>
        ))}
      </div>

      <div className="card">
        <h3 style={{ marginTop: 0 }}>Information quality issues</h3>
        <table>
          <thead>
            <tr><th>Severity</th><th>Dimension</th><th>Tag</th><th>Message</th></tr>
          </thead>
          <tbody>
            {(doc.quality_issues || []).map((i, idx) => (
              <tr key={idx}>
                <td><span className={`sev sev-${i.severity}`}>{i.severity}</span></td>
                <td>{i.dimension}</td>
                <td>{i.tag_value}</td>
                <td>{i.message}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div className="card">
        <h3 style={{ marginTop: 0 }}>Ask about this drawing</h3>
        <p style={{ color: "#6b7280", fontSize: 13, marginTop: -8 }}>
          e.g. "what is connected to XV-220?" or "what's downstream of XV-220 if it closes?"
        </p>
        <form className="chat-box" onSubmit={handleAsk}>
          <input type="text" value={question} onChange={(e) => setQuestion(e.target.value)} placeholder="Ask a connectivity or impact question..." />
          <button type="submit" disabled={asking}>{asking ? "Thinking..." : "Ask"}</button>
        </form>
        {answer && <div className="chat-answer">{answer}</div>}
      </div>
    </div>
  );
}
