#!/usr/bin/env bash
# Measure RSS of the built game in a given state (memory regression checks).
# Usage: bash tools/mem-probe.sh [--song=<name> ...]
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="$ROOT/export/release/macos/bin/Funkin.app/Contents/MacOS"
cd "$BIN_DIR" || { echo "build the game first"; exit 1; }

ARGS=("$@")
[ ${#ARGS[@]} -eq 0 ] && ARGS=(--song=tutorial --diff=1)
WAIT="${MEM_WAIT:-14}"

NC_WIDE="${NC_WIDE:-1}" ./Funkin "${ARGS[@]}" >/tmp/mem-probe.log 2>&1 &
PID=$!
sleep "$WAIT"

if ps -p $PID >/dev/null 2>&1; then
  RSS=$(ps -o rss= -p $PID | tr -d ' ')
  awk -v r="$RSS" -v a="${ARGS[*]}" 'BEGIN{printf "RSS %.0f MB   args: %s\n", r/1024, a}'
else
  echo "process exited early (crash?) - see /tmp/mem-probe.log"
  tail -5 /tmp/mem-probe.log
fi
kill $PID 2>/dev/null
wait $PID 2>/dev/null
exit 0
