#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
DB_PATH="$ROOT/db/game.db"

if [[ -f "$DB_PATH" ]]; then
  rm -f "$DB_PATH"
  echo "Removed $DB_PATH"
else
  echo "No database found at $DB_PATH"
fi

mkdir -p "$ROOT/db"
echo "Ready: $(dirname "$DB_PATH")"
