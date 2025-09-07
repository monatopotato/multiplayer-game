#!/usr/bin/env bash
set -euo pipefail

# Go to repo root → java/
ROOT="$(cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT/java"

# Build (skip tests for speed; change if you want)
mvn -q -DskipTests package

# Build runtime classpath (dependencies) and include compiled classes
DEPS=$(mvn -q \
  -Dexec.classpathScope=runtime \
  --non-recursive \
  org.codehaus.mojo:exec-maven-plugin:3.1.0:classpath \
  -Dexec.executable=echo \
  -Dexec.args='%classpath')

CP="target/classes:${DEPS}"

# Optional: read env for server port later if your code supports it
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-}"

# Run the server main
exec java -cp "$CP" games.multiplayer.GameServer
