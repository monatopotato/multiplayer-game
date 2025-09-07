#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Config
export SHINY_PORT="${SHINY_PORT:-5002}"
export DB_PATH="${DB_PATH:-$PWD/db/game.db}"

# Pick R binary (R or Rscript may be present)
if [[ -n "${R_BIN:-}" ]]; then
  RBIN="$R_BIN"
elif command -v R >/dev/null 2>&1; then
  RBIN="R"
elif command -v Rscript >/dev/null 2>&1; then
  RBIN="Rscript"
else
  echo "Error: R/Rscript not found. Add to PATH or set R_BIN." >&2
  exit 1
fi

# Launch Shiny using a project-local library (r-lib/<major.minor>)
# Use a *single-quoted* heredoc to avoid Bash expanding $major/$minor.
if [[ "$(basename "$RBIN")" =~ ^Rscript ]]; then
  # Rscript can read from stdin with '-'
  "$RBIN" - <<'RS'
ver <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep=".")
userlib <- file.path("r-lib", ver)
dir.create(userlib, recursive = TRUE, showWarnings = FALSE)
.libPaths(c(normalizePath(userlib, winslash = "/"), .libPaths()))

need <- c("shiny","DBI","RSQLite","dplyr")
inst <- rownames(installed.packages())
miss <- setdiff(need, inst)
if (length(miss) > 0) install.packages(miss, repos = "https://cloud.r-project.org", lib = .libPaths()[1])

shiny::runApp("r/app.R", host = "127.0.0.1", port = as.integer(Sys.getenv("SHINY_PORT","5002")))
RS
else
  # R supports --quiet/--slave nicely
  "$RBIN" --quiet --slave <<'RS'
ver <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep=".")
userlib <- file.path("r-lib", ver)
dir.create(userlib, recursive = TRUE, showWarnings = FALSE)
.libPaths(c(normalizePath(userlib, winslash = "/"), .libPaths()))

need <- c("shiny","DBI","RSQLite","dplyr")
inst <- rownames(installed.packages())
miss <- setdiff(need, inst)
if (length(miss) > 0) install.packages(miss, repos = "https://cloud.r-project.org", lib = .libPaths()[1])

shiny::runApp("r/app.R", host = "127.0.0.1", port = as.integer(Sys.getenv("SHINY_PORT","5002")))
RS
fi
