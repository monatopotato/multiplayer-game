#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p db
export R_PORT="${R_PORT:-8000}"

# pick R or Rscript (or use R_BIN to override)
if [[ -n "${R_BIN:-}" ]]; then
  RBIN="$R_BIN"
elif command -v R >/dev/null 2>&1; then
  RBIN="R"
elif command -v Rscript >/dev/null 2>&1; then
  RBIN="Rscript"
else
  echo "Error: R/Rscript not found. Set R_BIN or add R to PATH." >&2
  exit 1
fi

# Run an R snippet that sets a writable lib inside the repo and installs pkgs there
if [[ "$(basename "$RBIN")" =~ ^Rscript ]]; then
  "$RBIN" - <<'RS'
ver_short <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep=".")
userlib <- file.path("r-lib", ver_short)
dir.create(userlib, recursive = TRUE, showWarnings = FALSE)

# Prepend our project lib so installs go there
.libPaths(c(normalizePath(userlib, winslash = "/"), .libPaths()))

need <- c("plumber","DBI","RSQLite","dplyr","jsonlite")
inst <- rownames(installed.packages())
miss <- setdiff(need, inst)
if (length(miss) > 0) {
  install.packages(miss, repos = "https://cloud.r-project.org", lib = .libPaths()[1])
}

plumber::pr("r/plumber.R") |> plumber::pr_run(port = as.integer(Sys.getenv("R_PORT","8000")))
RS
else
  "$RBIN" --quiet --slave <<'RS'
ver_short <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep=".")
userlib <- file.path("r-lib", ver_short)
dir.create(userlib, recursive = TRUE, showWarnings = FALSE)

.libPaths(c(normalizePath(userlib, winslash = "/"), .libPaths()))

need <- c("plumber","DBI","RSQLite","dplyr","jsonlite")
inst <- rownames(installed.packages())
miss <- setdiff(need, inst)
if (length(miss) > 0) {
  install.packages(miss, repos = "https://cloud.r-project.org", lib = .libPaths()[1])
}

plumber::pr("r/plumber.R") |> plumber::pr_run(port = as.integer(Sys.getenv("R_PORT","8000")))
RS
fi
