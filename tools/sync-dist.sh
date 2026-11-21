#!/usr/bin/env bash
# Sync the built runtime into dist/bin so the portable bundle stays playable.
# Run after `lime build linux`.
set -e
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/export/release/linux/bin"
DST="$ROOT/dist/bin"

if [ ! -f "$SRC/Funkin" ]; then
  echo "No build found at $SRC/Funkin - run tools/build-linux.sh first" >&2
  exit 1
fi

mkdir -p "$DST"
cp -a "$SRC/Funkin" "$DST/Funkin"
cp -a "$SRC/lime.ndll" "$DST/lime.ndll"

# IMPORTANT: the manifest is regenerated on every build and must match the
# binary. If it is stale, newly added assets (images/atlases) resolve to null
# and silently fail to load - this bit us once with the modern menu atlas.
mkdir -p "$DST/manifest"
cp -a "$SRC/manifest/." "$DST/manifest/"

# Fonts are embedded=false in Project.xml, so they must exist on disk.
mkdir -p "$DST/assets/fonts"
cp -a "$SRC/assets/fonts/." "$DST/assets/fonts/"

echo "dist synced from export/release/linux/bin"
