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
# CI 环境（Meteoric 同款布局）：机器全局仓库不存在，依赖装在 $HOME/haxelib。
if [ ! -d "$SRC" ] && [ -d "$HOME/haxelib" ]; then
  SRC="$HOME/haxelib"
  echo "==> CI 模式：使用 $HOME/haxelib 作为依赖源"
fi
if [ ! -d "$SRC" ]; then
  echo "System haxelib repo not found: $SRC" >&2
  echo "Set HAXELIB_SOURCE to your haxelib repository path." >&2
  exit 1
fi

rm -rf .haxelib
mkdir -p .haxelib
for d in "$SRC"/*; do
  b="$(basename "$d")"
  case "$b" in flixel|flixel-addons|flixel-ui|openfl|lime) continue;; esac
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

# lime：本地开发 = 机器全局仓库的 dev checkout（~/lime-full）；
# CI = setup-lime-sdl3.sh 组装的 /tmp/lime-full。两种情况都走 .dev 指针，
# 不软链整个仓库（软链会让 .dev 指向不存在的路径）。
LIME_DEV="${LIME_DEV:-}"
if [ -z "$LIME_DEV" ] && [ -f "$SRC/lime/.dev" ]; then
  LIME_DEV="$(cat "$SRC/lime/.dev")"
fi
if [ -z "$LIME_DEV" ] && [ -d /tmp/lime-full ]; then
  LIME_DEV=/tmp/lime-full
fi
if [ -n "$LIME_DEV" ] && [ -d "$LIME_DEV" ]; then
  mkdir -p ".haxelib/lime"
  echo "8.2.2" > ".haxelib/lime/.current"
  echo "$LIME_DEV" > ".haxelib/lime/.dev"
  echo "==> lime dev -> $LIME_DEV"
else
  echo "警告：找不到 lime dev checkout（本地 ~/lime-full 或 CI /tmp/lime-full）" >&2
fi

# NEKOPATH 兜底顺序：环境已设 > CI 的 $HOME/neko > 本机 Intel Homebrew 路径
if [ -z "${NEKOPATH:-}" ]; then
  if [ -d "$HOME/neko" ]; then
    export NEKOPATH="$HOME/neko"
  else
    export NEKOPATH="/usr/local/lib/neko"
  fi
fi
export HAXELIB_PATH="$ROOT/.haxelib"
echo "Project-local haxelib repo ready at $ROOT/.haxelib"
haxelib list 2>&1 | grep -E "^(flixel|openfl)[: ]" || true
