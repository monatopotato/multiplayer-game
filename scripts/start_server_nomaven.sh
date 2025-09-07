#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v java >/dev/null 2>&1; then
  echo "JDK 17+ required. Install it and retry." >&2; exit 1
fi

mkdir -p java/lib java/target/classes

# Lib versions
GSON_V=2.11.0
SQLITE_V=3.46.0.0
SLF4J_V=2.0.13

# URLs
GSON_URL="https://repo1.maven.org/maven2/com/google/code/gson/gson/${GSON_V}/gson-${GSON_V}.jar"
SQLITE_URL="https://repo1.maven.org/maven2/org/xerial/sqlite-jdbc/${SQLITE_V}/sqlite-jdbc-${SQLITE_V}.jar"
SLF4J_API_URL="https://repo1.maven.org/maven2/org/slf4j/slf4j-api/${SLF4J_V}/slf4j-api-${SLF4J_V}.jar"
SLF4J_SIMPLE_URL="https://repo1.maven.org/maven2/org/slf4j/slf4j-simple/${SLF4J_V}/slf4j-simple-${SLF4J_V}.jar"

dl() {
  local url="$1" out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl --ssl-no-revoke -fL -o "$out" "$url" || curl -k -fL -o "$out" "$url"
  elif command -v powershell.exe >/dev/null 2>&1; then
    powershell.exe -NoProfile -Command "Invoke-WebRequest -UseBasicParsing -Uri '$url' -OutFile '$out'"
  elif command -v wget >/dev/null 2>&1; then
    wget --no-check-certificate -O "$out" "$url"
  else
    echo "Need curl, PowerShell, or wget to download $url" >&2; return 1
  fi
  [ -s "$out" ] || { echo "Download failed for $url" >&2; return 1; }
}

# Download libs if missing
[ -f "java/lib/gson-${GSON_V}.jar" ]              || dl "$GSON_URL"          "java/lib/gson-${GSON_V}.jar"
[ -f "java/lib/sqlite-jdbc-${SQLITE_V}.jar" ]     || dl "$SQLITE_URL"        "java/lib/sqlite-jdbc-${SQLITE_V}.jar"
[ -f "java/lib/slf4j-api-${SLF4J_V}.jar" ]        || dl "$SLF4J_API_URL"     "java/lib/slf4j-api-${SLF4J_V}.jar"
[ -f "java/lib/slf4j-simple-${SLF4J_V}.jar" ]     || dl "$SLF4J_SIMPLE_URL"  "java/lib/slf4j-simple-${SLF4J_V}.jar"

# Compile (argfile inside repo to avoid //tmp UNC issues on Windows)
ARGFILE="java/target/sources.list"
find java/src/main/java -name "*.java" > "$ARGFILE"
javac -cp "java/lib/*" -d java/target/classes @"$ARGFILE"

# Run server (Windows uses ';' in classpath)
export DB_PATH="$ROOT/db/game.db"
java -cp "java/target/classes;java/lib/*" games.multiplayer.GameServer
