#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Python venv
if [ ! -d ".venv" ]; then
  python -m venv .venv
fi
# shellcheck disable=SC1091
if [ -f ".venv/Scripts/activate" ]; then
  source .venv/Scripts/activate    # Windows Git Bash
else
  source .venv/bin/activate        # macOS/Linux
fi

pip install -q -r web/requirements.txt

# Point to your Java server (adjust if needed)
export TTT_SERVER_HOST="${TTT_SERVER_HOST:-127.0.0.1}"
export TTT_SERVER_PORT="${TTT_SERVER_PORT:-5000}"

python web/app.py
