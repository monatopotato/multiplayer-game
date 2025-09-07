# plumber.R
# Run with: plumber::pr("r/plumber.R") %>% pr_run(port = 8000)

library(plumber)
library(DBI)
library(RSQLite)
library(dplyr)
library(jsonlite)

# --- DB setup ---------------------------------------------------------------
db_path <- Sys.getenv("DB_PATH", unset = file.path("db", "game.db"))
dir.create(dirname(db_path), showWarnings = FALSE, recursive = TRUE)
con <- dbConnect(RSQLite::SQLite(), db_path)

# Pragmas for better defaults
dbExecute(con, "PRAGMA foreign_keys = ON;")
dbExecute(con, "PRAGMA journal_mode = WAL;")
dbExecute(con, "PRAGMA synchronous = NORMAL;")

# Schema (idempotent)
dbExecute(con, "
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  elo  REAL NOT NULL DEFAULT 1000,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
")
dbExecute(con, "
CREATE TABLE IF NOT EXISTS matches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  p1 TEXT NOT NULL,
  p2 TEXT NOT NULL,
  winner TEXT,
  result TEXT NOT NULL CHECK (result IN ('win','draw')),
  moves TEXT,
  ts DATETIME DEFAULT CURRENT_TIMESTAMP
);
")
dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_users_elo ON users(elo DESC);")
dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_matches_ts ON matches(ts DESC);")
dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_matches_players ON matches(p1, p2);")

ensure_user <- function(name) {
  if (is.null(name) || !nzchar(name)) return(invisible(FALSE))
  tryCatch({
    dbExecute(con, "INSERT OR IGNORE INTO users(name) VALUES (?)", params = list(name))
  }, error = function(e) {})
  invisible(TRUE)
}

# --- Helpers ---------------------------------------------------------------
k_factor <- as.numeric(Sys.getenv("ELO_K", "32"))

compute_elo <- function(e1, e2, result) {
  # result: "p1", "p2", or "draw"
  E1 <- 1 / (1 + 10 ^ ((e2 - e1) / 400))
  s1 <- switch(result, p1 = 1, p2 = 0, draw = 0.5, 0.5)
  e1n <- e1 + k_factor * (s1 - E1)
  e2n <- e2 + k_factor * ((1 - s1) - (1 - E1))
  list(e1n = e1n, e2n = e2n)
}

# TicTacToe greedy AI: center > win > block > first open
ttt_ai_move <- function(state, ai = "O") {
  s <- unlist(strsplit(state, ""))
  if (length(s) != 9) return(-1)
  wins <- rbind(
    c(1,2,3), c(4,5,6), c(7,8,9),
    c(1,4,7), c(2,5,8), c(3,6,9),
    c(1,5,9), c(3,5,7)
  )
  if (s[5] == " ") return(4) # zero-based index 4
  # win
  for (i in seq_len(nrow(wins))) {
    line <- wins[i,]; chars <- s[line]
    if (sum(chars == ai) == 2 && sum(chars == " ") == 1)
      return(line[which(chars == " ")] - 1)
  }
  # block
  opp <- if (ai == "X") "O" else "X"
  for (i in seq_len(nrow(wins))) {
    line <- wins[i,]; chars <- s[line]
    if (sum(chars == opp) == 2 && sum(chars == " ") == 1)
      return(line[which(chars == " ")] - 1)
  }
  # first open
  open <- which(s == " ")
  if (length(open) > 0) return(open[1] - 1)
  -1
}

# Ensure clean disconnect on stop
reg.finalizer(environment(), function(e) {
  try(dbDisconnect(con), silent = TRUE)
}, onexit = TRUE)

# --- CORS (optional, handy if you add a browser UI) ------------------------
#* @filter cors
function(req, res) {
  res$setHeader("Access-Control-Allow-Origin", "*")
  res$setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
  res$setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization")
  if (req$REQUEST_METHOD == "OPTIONS") {
    res$status <- 200
    return(list())
  }
  forward()
}

# --- Healthcheck -----------------------------------------------------------
#* Liveness probe
#* @serializer json list(auto_unbox=TRUE)
#* @get /health
function() list(status = "ok", db = basename(db_path))

# --- Elo update ------------------------------------------------------------
#* Update Elo after a match (result in {'p1','p2','draw'})
#* @serializer json list(auto_unbox=TRUE)
#* @param p1
#* @param p2
#* @param result
#* @get /elo/update
function(p1, p2, result = "draw") {
  if (is.null(p1) || is.null(p2)) return(list(error = "p1 and p2 required"))

  ensure_user(p1); ensure_user(p2)
  u <- dbGetQuery(con,
    "SELECT name, elo FROM users WHERE name IN (?,?)",
    params = list(p1, p2)
  )
  e1 <- if ("elo" %in% names(u) && p1 %in% u$name) u$elo[u$name == p1] else 1000
  e2 <- if ("elo" %in% names(u) && p2 %in% u$name) u$elo[u$name == p2] else 1000

  out <- compute_elo(e1, e2, result)
  dbExecute(con, "UPDATE users SET elo=? WHERE name=?", params = list(out$e1n, p1))
  dbExecute(con, "UPDATE users SET elo=? WHERE name=?", params = list(out$e2n, p2))

  list(p1 = list(old = e1, new = out$e1n),
       p2 = list(old = e2, new = out$e2n),
       result = result)
}

# --- Leaderboard -----------------------------------------------------------
#* Top-N leaderboard
#* @serializer json list(auto_unbox=TRUE)
#* @param n:int
#* @get /stats/leaderboard
function(n = 10) {
  n <- as.integer(n)
  dbGetQuery(con,
    sprintf("SELECT name, ROUND(elo,1) AS elo FROM users ORDER BY elo DESC LIMIT %d", n)
  )
}

# --- Recent matches --------------------------------------------------------
#* Recent matches
#* @serializer json list(auto_unbox=TRUE)
#* @param n:int
#* @get /stats/recent
function(n = 20) {
  n <- as.integer(n)
  dbGetQuery(con, sprintf("
    SELECT ts, p1, p2, COALESCE(winner,'draw') AS outcome, result, moves
    FROM matches
    ORDER BY ts DESC LIMIT %d", n
  ))
}

# --- Simple AI -------------------------------------------------------------
#* Greedy TicTacToe AI move (0..8). 'state' is 9 chars using 'X','O',' '.
#* @serializer json list(auto_unbox=TRUE)
#* @param state
#* @param ai
#* @get /ai/move
function(state, ai = "O") {
  if (is.null(state) || nchar(state) != 9) return(list(move = -1))
  idx <- ttt_ai_move(state, ai)
  list(move = idx)
}
