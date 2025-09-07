#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v java >/dev/null 2>&1; then
  echo "JDK 17+ required." >&2; exit 1
fi

# Ensure libs exist (same set as server for consistency)
GSON_V=2.11.0
SQLITE_V=3.46.0.0
SLF4J_V=2.0.13
for J in "gson-${GSON_V}.jar" "sqlite-jdbc-${SQLITE_V}.jar" "slf4j-api-${SLF4J_V}.jar" "slf4j-simple-${SLF4J_V}.jar"; do
  if [ ! -f "java/lib/$J" ]; then
    echo "Missing java/lib/$J. Run ./scripts/start_server_nomaven.sh once to fetch libs." >&2
    exit 1
  fi
done

# Compile if needed
if [ ! -d java/target/classes ] || [ -z "$(ls -A java/target/classes 2>/dev/null || true)" ]; then
  mkdir -p java/target/classes
  ARGFILE="java/target/sources.list"
  find java/src/main/java -name "*.java" > "$ARGFILE"
  javac -cp "java/lib/*" -d java/target/classes @"$ARGFILE"
fi

USER_ARG="${1:-player$RANDOM}"
java -cp "java/target/classes;java/lib/*" games.multiplayer.Client "$USER_ARG"
