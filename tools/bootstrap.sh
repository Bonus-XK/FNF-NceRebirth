#!/usr/bin/env bash
# NovaComet Rebirth - one-shot toolchain + haxelib bootstrap
# Run from anywhere:  bash tools/bootstrap.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

HAXE_VER=4.3.7
NEKO_VER=2.4.1
NEKO_TAG=v2-4-1

echo "=== [1/4] Haxe $HAXE_VER ==="
if [ ! -x tools/haxe/haxe ]; then
  mkdir -p tools/haxe
  curl -L --fail --retry 2 -o /tmp/nc-haxe.tar.gz \
    "https://github.com/HaxeFoundation/haxe/releases/download/$HAXE_VER/haxe-$HAXE_VER-linux64.tar.gz"
  tar -xzf /tmp/nc-haxe.tar.gz -C tools/haxe --strip-components=1
fi

echo "=== [2/4] Neko $NEKO_VER ==="
if [ ! -x tools/neko/neko ]; then
  mkdir -p tools/neko
  curl -L --fail --retry 2 -o /tmp/nc-neko.tar.gz \
    "https://github.com/HaxeFoundation/neko/releases/download/$NEKO_TAG/neko-$NEKO_VER-linux64.tar.gz"
  tar -xzf /tmp/nc-neko.tar.gz -C tools/neko --strip-components=1
fi

source tools/env.sh

echo "=== [3/4] haxelib repo ==="
mkdir -p "$HAXELIB_PATH"
haxelib setup "$HAXELIB_PATH"

echo "=== [4/4] libraries (latest, no downgrade) ==="
for lib in flixel flixel-addons flixel-ui hscript newgrounds openfl lime polymod hxcpp; do
  echo "--- $lib ---"
  haxelib install "$lib" 2>&1 | tail -3 || true
done

echo "=== [5/5] compatibility patches ==="
bash tools/patch-jsonpath.sh

echo "=== versions ==="
haxe -version
haxelib list | grep -E "flixel|openfl|lime|hscript|newgrounds|polymod" || true
echo "Bootstrap complete. Use: source tools/env.sh && lime test linux"
