#!/usr/bin/env bash
# NovaComet Rebirth - reproducible macOS release build.
#
# Uses the project-local .haxelib repo (created by tools/setup-haxelib.sh) so
# the build does NOT mutate the machine-wide haxelib pointers (which other
# projects such as FNF-MeteoricEngine share).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ ! -d "$ROOT/.haxelib/flixel" ]; then
  bash "$ROOT/tools/setup-haxelib.sh"
fi

export NEKOPATH="${NEKOPATH:-/usr/local/lib/neko}"
# IMPORTANT: run from the project root - haxelib treats the cwd-local
# .haxelib/ as the repository when HAXELIB_PATH is set explicitly.
cd "$ROOT"
export HAXELIB_PATH="$ROOT/.haxelib"

echo "Building macOS release (project-local haxelib pins)..."
haxelib run lime build mac -release "$@"
echo "Build output: export/release/macos/bin/Funkin.app"
