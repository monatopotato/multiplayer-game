const el = (sel) => document.querySelector(sel);

// Generate a **per-tab** id and keep it in sessionStorage
let CID = sessionStorage.getItem("cid");
if (!CID) {
  CID = (typeof crypto !== "undefined" && crypto.randomUUID) ? crypto.randomUUID()
       : String(Math.random()).slice(2);
  sessionStorage.setItem("cid", CID);
}

const boardEl = el("#board"), logEl = el("#log"), statusEl = el("#status"), whoEl = el("#who");
let joined = false, polling = null;

const hdrs = () => ({ "Content-Type": "application/json", "X-Client-ID": CID });

// Build board
for (let i = 0; i < 9; i++) {
  const c = document.createElement("div");
  c.className = "cell empty";
  c.dataset.idx = i;
  c.textContent = i;
  c.onclick = async () => {
    if (!joined) return;
    await fetch("/api/move", { method:"POST", headers: hdrs(), body: JSON.stringify({ cid: CID, idx: i }) });
  };
  boardEl.appendChild(c);
}

el("#btnJoin").onclick = async () => {
  const username = el("#username").value.trim();
  if (!username) { alert("Enter a username"); return; }
  const r = await fetch("/api/join", { method:"POST", headers: hdrs(), body: JSON.stringify({ cid: CID, username }) });
  const j = await r.json();
  if (!j.ok) { alert(j.error || "join failed"); return; }
  joined = true;
  el("#join").style.display = "none";
  el("#game").style.display = "block";
  startPolling();
};

el("#btnAI").onclick = async () => {
  await fetch("/api/ai", { method:"POST", headers: hdrs(), body: JSON.stringify({ cid: CID }) });
};

el("#btnLeave").onclick = async () => {
  await fetch("/api/leave", { method:"POST", headers: hdrs(), body: JSON.stringify({ cid: CID }) });
  joined = false;
  stopPolling();
  location.reload();
};

// Optional: “New Player” button to force a fresh tab id
const newBtn = document.getElementById("btnNewId");
if (newBtn) {
  newBtn.onclick = () => { sessionStorage.removeItem("cid"); location.reload(); };
}

function render(state, next, messages, user, winner) {
  const arr = (state || "         ").split("");
  boardEl.querySelectorAll(".cell").forEach((cell, i) => {
    const v = arr[i] || " ";
    if (v === " ") { cell.textContent = i; cell.className = "cell empty"; }
    else { cell.textContent = v; cell.className = "cell"; }
  });
  whoEl.textContent = user ? `You are: ${user}` : "";
  statusEl.textContent = winner ? winner : `Next to move: ${next}`;
  logEl.textContent = (messages || []).join("\n");
}

async function poll() {
  const r = await fetch("/api/state", { headers: { "X-Client-ID": CID } });
  const j = await r.json();
  if (!j.connected) return;
  render(j.state, j.next, j.messages, j.username, j.winner);
}
function startPolling() { poll(); polling = setInterval(poll, 700); }
function stopPolling() { if (polling) { clearInterval(polling); polling = null; } }

// Clean up on tab close
window.addEventListener("beforeunload", () => {
  navigator.sendBeacon("/api/leave", new Blob([JSON.stringify({ cid: CID })], { type: "application/json" }));
});
