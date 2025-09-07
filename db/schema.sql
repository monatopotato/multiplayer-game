PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;

CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  elo REAL NOT NULL DEFAULT 1000,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS matches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  p1 TEXT NOT NULL,
  p2 TEXT NOT NULL,
  winner TEXT,                         -- winner name; NULL/'' for draw
  result TEXT NOT NULL CHECK (result IN ('win','draw')),
  moves TEXT,                          -- optional: comma-separated move list
  ts DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY(p1) REFERENCES users(name) ON UPDATE CASCADE ON DELETE SET NULL,
  FOREIGN KEY(p2) REFERENCES users(name) ON UPDATE CASCADE ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_users_elo ON users(elo DESC);
CREATE INDEX IF NOT EXISTS idx_matches_ts ON matches(ts DESC);
CREATE INDEX IF NOT EXISTS idx_matches_players ON matches(p1,p2);

CREATE VIEW IF NOT EXISTS leaderboard AS
SELECT name, ROUND(elo,1) AS elo, created_at
FROM users
ORDER BY elo DESC;
