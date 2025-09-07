#!/usr/bin/env bash
set -euo pipefail

# Go to repo root → java/
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT/java"

# Build (ensure client class exists)
mvn -q -DskipTests package

# Runtime classpath
DEPS=$(mvn -q \
  -Dexec.classpathScope=runtime \
  --non-recursive \
  org.codehaus.mojo:exec-maven-plugin:3.1.0:classpath \
  -Dexec.executable=echo \
  -Dexec.args='%classpath')

CP="target/classes:${DEPS}"

# Username argument (default: player + random)
USER_ARG="${1:-player$RANDOM}"

# Launch client (connects to 127.0.0.1:5000 per your Client.java)
exec java -cp "$CP" games.multiplayer.Client "$USER_ARG"
