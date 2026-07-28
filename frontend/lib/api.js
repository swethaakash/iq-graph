const API_BASE = process.env.NEXT_PUBLIC_API_URL || "http://localhost:3001";

export async function listDocuments() {
  const res = await fetch(`${API_BASE}/api/documents`);
  if (!res.ok) throw new Error("Failed to load documents");
  return res.json();
}

export async function getDocument(id) {
  const res = await fetch(`${API_BASE}/api/documents/${id}`);
  if (!res.ok) throw new Error("Failed to load document");
  return res.json();
}

export async function getGraph(id) {
  const res = await fetch(`${API_BASE}/api/documents/${id}/graph`);
  if (!res.ok) throw new Error("Failed to load graph");
  return res.json();
}

export async function uploadDocument({ name, pidFile, lineListFile }) {
  const form = new FormData();
  form.append("name", name || "");
  form.append("pid_file", pidFile);
  if (lineListFile) form.append("line_list_file", lineListFile);

  const res = await fetch(`${API_BASE}/api/documents`, { method: "POST", body: form });
  if (!res.ok) throw new Error("Upload failed");
  return res.json();
}

export async function askQuestion(id, question) {
  const res = await fetch(`${API_BASE}/api/documents/${id}/query`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ question }),
  });
  return res.json();
}
