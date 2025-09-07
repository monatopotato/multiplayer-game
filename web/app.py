import os, uuid
from flask import Flask, render_template, request, jsonify
from tttclient import JavaClient

SERVER_HOST = os.getenv("TTT_SERVER_HOST", "127.0.0.1")
SERVER_PORT = int(os.getenv("TTT_SERVER_PORT", "5000"))

app = Flask(__name__, static_folder="static", template_folder="templates")
app.secret_key = os.getenv("FLASK_SECRET", "dev-" + str(uuid.uuid4()))

# Keep Java clients per **tab** using a client id sent by the browser
clients = {}  # cid -> JavaClient

def get_cid(require=True):
    # Prefer header; fall back to JSON/body or query param
    cid = request.headers.get("X-Client-ID") or request.args.get("cid")
    if not cid and request.is_json:
        try:
            cid = (request.get_json(silent=True) or {}).get("cid")
        except Exception:
            cid = None
    if require and not cid:
        raise ValueError("missing client id")
    return cid

@app.route("/")
def index():
    return render_template("index.html")

@app.post("/api/join")
def api_join():
    try:
        cid = get_cid()
    except ValueError:
        return jsonify({"ok": False, "error": "missing client id"}), 400
    data = request.get_json(force=True)
    username = (data.get("username") or "").strip()
    if not username:
        return jsonify({"ok": False, "error": "username required"}), 400

    jc = clients.get(cid)
    if jc and jc.alive:
        return jsonify({"ok": True, "already": True})

    try:
        clients[cid] = JavaClient(username, SERVER_HOST, SERVER_PORT)
        return jsonify({"ok": True})
    except Exception as e:
        return jsonify({"ok": False, "error": str(e)}), 500

@app.get("/api/state")
def api_state():
    try:
        cid = get_cid()
    except ValueError:
        return jsonify({"connected": False})
    jc = clients.get(cid)
    if not jc:
        return jsonify({"connected": False})
    s = jc.gs.state
    cx, co = s.count("X"), s.count("O")
    next_sym = "X" if cx == co else "O"
    return jsonify({
        "connected": jc.gs.connected,
        "state": s,
        "messages": jc.gs.messages[-10:],
        "winner": jc.gs.winner,
        "next": next_sym,
        "username": jc.gs.username
    })

@app.post("/api/move")
def api_move():
    try:
        cid = get_cid()
    except ValueError:
        return jsonify({"ok": False, "error": "missing client id"}), 400
    jc = clients.get(cid)
    if not jc:
        return jsonify({"ok": False, "error": "not joined"}), 400
    idx = int((request.get_json(force=True) or {}).get("idx", -1))
    jc.move(idx)
    return jsonify({"ok": True})

@app.post("/api/ai")
def api_ai():
    try:
        cid = get_cid()
    except ValueError:
        return jsonify({"ok": False, "error": "missing client id"}), 400
    jc = clients.get(cid)
    if not jc:
        return jsonify({"ok": False, "error": "not joined"}), 400
    jc.ai()
    return jsonify({"ok": True})

@app.post("/api/leave")
def api_leave():
    try:
        cid = get_cid()
    except ValueError:
        return jsonify({"ok": True})
    jc = clients.pop(cid, None)
    if jc:
        jc.close()
    return jsonify({"ok": True})

if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5001, debug=True)
