#!/usr/bin/env bash
# NovaComet Rebirth - Linux launcher
set -e
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

cd "$HERE/bin"

if [ ! -x ./Funkin ]; then
  echo "Error: game binary 'Funkin' not found in $HERE/bin" >&2
  exit 1
fi

echo "Starting NovaComet Rebirth..."
exec ./Funkin "$@"
