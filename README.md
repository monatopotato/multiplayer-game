# Multiplayer Tic-Tac-Toe (No-Maven Default)
**Java (sockets) + R (Elo/AI) + Flask (web UI) + SQLite**

This repo runs **by default without Maven**. The helper scripts compile with `javac`, fetch the few needed jars, and launch everything locally.

---

## 0) Prerequisites

- **Java 17+ JDK**
- **Python 3.9+**
- **R (64-bit)**

> **Windows (Git Bash) – add R to PATH for this session (adjust version if needed):**
>
> ```bash
> export PATH="/c/Program Files/R/R-4.5.1/bin:$PATH"
> ```

---

## 1) Repository Layout
```bash
multiplayer-game/
├─ scripts/
│ ├─ start_r.sh # start R plumber API (auto-installs pkgs to r-lib/)
│ ├─ start_server_nomaven.sh # start Java server (downloads jars + javac)
│ ├─ start_client_nomaven.sh # CLI client (no Maven)
│ ├─ start_web.sh # Flask website (creates venv + runs app)
│ ├─ start_shiny.sh # Shiny leaderboard (optional)
│ └─ reset_db.sh # wipe db/game.db
├─ db/
│ └─ game.db # created at runtime (gitignored)
├─ r/
│ ├─ plumber.R # /ai/move, /elo/update, /stats/*
│ └─ app.R # Shiny dashboard (optional)
├─ java/
│ ├─ pom.xml # (not required; we default to no-Maven)
│ └─ src/main/java/games/multiplayer/
│ ├─ Message.java
│ ├─ Board.java
│ ├─ Db.java
│ ├─ RClient.java
│ ├─ GameServer.java
│ ├─ SimpleAI.java
│ └─ Client.java
└─ web/
├─ app.py
├─ tttclient.py
├─ requirements.txt
├─ templates/{base.html,index.html}
└─ static/{style.css,app.js}
```
---

## 2) Architecture (How It Fits Together)
```bash
Browser tab ──HTTP──> Flask (web/)
│ per-tab TCP bridge (tttclient.py)
│
└──TCP──> Java GameServer
├─ Board: rules / winner
├─ Db: SQLite writes
├─ RClient: calls R API (AI + Elo)
└─ SimpleAI: fallback if R is down
│
└──HTTP──> R plumber API (r/)
├─ /ai/move
├─ /elo/update
└─ /stats/*
```

---

## 3) Run Everything (No-Maven path)

Open **three terminals** in the repo root.

### 3.1) Start the R API (Elo + AI)
```bash
cd multiplayer-game
export DB_PATH="$PWD/db/game.db"     # R and Java MUST share this exact path
./scripts/start_r.sh
# (Optional sanity check in another terminal)
curl http://127.0.0.1:8000/health
```

### 3.2) Start the Java Game Server (No Maven)
```bash
export DB_PATH="$PWD/db/game.db"
export R_BASE_URL="http://127.0.0.1:5001"
./scripts/start_server_nomaven.sh
```

### 3.3) Start the Local Website (Flask UI)
```bash
./scripts/start_web.sh
# Open http://127.0.0.1:5001 in TWO browser tabs/windows
# Enter two different usernames and click cells to play

Each browser tab = one player (per-tab Client-ID).
If you duplicated a tab and it reused the same identity, click New Player or open an incognito tab.
```
---

## 4) Leaderboard & Recent Matches
### 4.1) Quick JSON via R endpoints

Leaderboard: http://127.0.0.1:5002/stats/leaderboard?n=10

Recent: http://127.0.0.1:5002/stats/recent?n=20

### 4.2) Shiny dashboard (nicer tables)
```bash
export DB_PATH="$PWD/db/game.db"
./scripts/start_shiny.sh
# Open the printed URL (e.g., http://127.0.0.1:5002)


Note: Elo updates only if the R API was running when the match ended.
Matches are still recorded by Java even if R is offline.
```
---

## 5) What Each Part Does
### Java (java/)

* GameServer.java — Accepts TCP clients; pairs players; assigns X/O; validates moves via Board; broadcasts state; writes matches; calls R /elo/update; supports ai_request (R or SimpleAI).

* Board.java — 3×3 state, turn logic, legal moves, win/draw detection.

* Db.java — Opens/initializes SQLite; ensures users/matches; inserts rows.

* RClient.java — Calls R /ai/move (suggested move) and /elo/update (ratings).

* SimpleAI.java — Greedy fallback (center ➜ win ➜ block ➜ first open) if R is down.

* Client.java — Pretty CLI client that renders an ASCII board.

### R (r/)

* plumber.R

    * GET /ai/move?state=.........&ai=X|O → { "move": idx }

    * GET /elo/update?p1=&p2=&result=p1|p2|draw → updates ratings

    * GET /stats/leaderboard?n= / GET /stats/recent?n= → JSON for UI

    * Uses the same DB_PATH as Java (share one SQLite file)

* app.R (Shiny) — Auto-refreshing tables of leaderboard & recent matches.

### Flask Website (web/)

* app.py — Serves the page & JSON. One tab = one player (unique Client-ID).

* tttclient.py — Maintains a live TCP connection to the Java server per tab.

* index.html / app.js — Clickable board; polls /api/state; sends /api/move and /api/ai.
---
## 6) Handy Scripts
```bash
./scripts/reset_db.sh              # wipe db/game.db
./scripts/start_r.sh               # start R API (installs to r-lib/ if needed)
./scripts/start_server_nomaven.sh  # start Java server (no Maven)
./scripts/start_client_nomaven.sh <name>
./scripts/start_web.sh             # start Flask website
./scripts/start_shiny.sh           # start Shiny dashboard
```
---
## 7) Troubleshooting

* Website won’t open / refused
    * Make sure ./scripts/start_web.sh is running and use http://127.0.0.1:5001
 (note :5001). Allow firewall on first run.

* Both tabs act as one player
    * The site uses a per-tab Client-ID. Click New Player or open an incognito tab.

* Empty leaderboard/recent
    * Play a match to completion (look for match_end). Confirm both Java & R share the same DB_PATH.

* R can’t install packages / Program Files not writable
    * Scripts install to a local r-lib/<Rversion> folder in the repo. If R isn’t found on Windows:

```bash
export PATH="/c/Program Files/R/R-4.5.1/bin:$PATH"
```