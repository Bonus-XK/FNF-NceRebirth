#!/usr/bin/env bash
# NovaComet Rebirth - build an isolated, project-local haxelib repository.
#
# The four libraries this engine pins (flixel 6.2.0, flixel-addons 4.0.1,
# flixel-ui 2.6.5, openfl 9.4.1) live in real directories with their own
# .current pointer files; everything else is symlinked from the machine-wide
# repo. This keeps `haxelib set` from affecting other Haxe projects.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SRC="${HAXELIB_SOURCE:-/usr/local/lib/haxe/lib}"
if [ ! -d "$SRC" ]; then
  echo "System haxelib repo not found: $SRC" >&2
  echo "Set HAXELIB_SOURCE to your haxelib repository path." >&2
  exit 1
fi

rm -rf .haxelib
mkdir -p .haxelib
for d in "$SRC"/*; do
  b="$(basename "$d")"
  case "$b" in flixel|flixel-addons|flixel-ui|openfl) continue;; esac
  ln -sfn "$d" ".haxelib/$b"
done

for spec in "flixel 6.2.0" "flixel-addons 4.0.1" "flixel-ui 2.6.5" "openfl 9.4.1"; do
  set -- $spec; lib="$1"; ver="$2"
  mkdir -p ".haxelib/$lib"
  for vd in "$SRC/$lib"/*/; do
    ln -sfn "$vd" ".haxelib/$lib/$(basename "$vd")"
  done
  echo "$ver" > ".haxelib/$lib/.current"
done

export NEKOPATH="${NEKOPATH:-/usr/local/lib/neko}"
export HAXELIB_PATH="$ROOT/.haxelib"
echo "Project-local haxelib repo ready at $ROOT/.haxelib"
haxelib list 2>&1 | grep -E "^(flixel|openfl)[: ]" || true
