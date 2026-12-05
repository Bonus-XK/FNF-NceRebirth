#!/usr/bin/env bash
# NovaComet Rebirth - local Haxe toolchain environment
# Usage: source tools/env.sh   (then haxe/haxelib/lime are on PATH)

export NC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PATH="$NC_ROOT/tools/haxe:$NC_ROOT/tools/neko:$NC_ROOT/tools/bin:$PATH"
export LD_LIBRARY_PATH="$NC_ROOT/tools/neko${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export HAXELIB_PATH="$NC_ROOT/tools/haxelib"

# haxelib repository mirror (official), can be overridden
export HAXELIB_REPOSITORY="${HAXELIB_REPOSITORY:-https://lib.haxe.org}"

# Bake the current git state into source/GitVersion.hx before each build so
# binaries can report what they were built from (FPS badge VER line, crash logs).
"$NC_ROOT/tools/gen_gitinfo.sh" >/dev/null

echo "NovaComet toolchain ready: haxe $(haxe -version 2>/dev/null), neko $(neko -version 2>/dev/null | head -1)"
