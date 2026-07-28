import { useEffect, useState } from "react";
import Link from "next/link";
import { listDocuments, uploadDocument } from "../lib/api";

export default function Home() {
  const [documents, setDocuments] = useState([]);
  const [name, setName] = useState("");
  const [pidFile, setPidFile] = useState(null);
  const [lineListFile, setLineListFile] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  useEffect(() => {
    listDocuments().then(setDocuments).catch(() => {});
  }, []);

  async function handleSubmit(e) {
    e.preventDefault();
    if (!pidFile) return setError("Choose a P&ID image first.");
    setBusy(true);
    setError(null);
    try {
      const doc = await uploadDocument({ name, pidFile, lineListFile });
      setDocuments((prev) => [doc, ...prev]);
      setName("");
      setPidFile(null);
      setLineListFile(null);
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="page">
      <div className="header">
        <h1>IQ-Graph</h1>
        <span className="tag">Information quality for P&IDs</span>
      </div>

      <div className="card">
        <h3 style={{ marginTop: 0 }}>Upload a P&ID</h3>
        <form onSubmit={handleSubmit}>
          <label>Document name (optional)</label>
          <input type="text" value={name} onChange={(e) => setName(e.target.value)} placeholder="P&ID-1001-A" />

          <label>P&ID image (PNG/JPG)</label>
          <input type="file" accept="image/*" onChange={(e) => setPidFile(e.target.files[0])} />

          <label>Line list CSV (optional, improves quality checks)</label>
          <input type="file" accept=".csv" onChange={(e) => setLineListFile(e.target.files[0])} />

          {error && <p style={{ color: "#dc2626", fontSize: 13 }}>{error}</p>}
          <button type="submit" disabled={busy}>{busy ? "Processing..." : "Upload & Analyze"}</button>
        </form>
      </div>

      <div className="card">
        <h3 style={{ marginTop: 0 }}>Documents</h3>
        {documents.length === 0 && <p style={{ color: "#6b7280", fontSize: 14 }}>No documents yet -- upload one above to get started.</p>}
        <div className="doc-list">
          {documents.map((doc) => (
            <Link key={doc.id} href={`/documents/${doc.id}`}>
              {doc.name} -- score {doc.quality_score}/100, {doc.issue_count} issue(s)
            </Link>
          ))}
        </div>
      </div>
    </div>
  );
}
