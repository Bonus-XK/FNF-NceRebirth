#!/usr/bin/env bash
# Sanity tests for the script layer (Lua dialect + hscript-meteoric runtime).
# Exits non-zero on failure, so it can be wired into CI or pre-commit later.
set -e
cd "$(dirname "$0")/.."
source tools/env.sh >/dev/null 2>&1
haxe -lib hscript-meteoric -cp source -cp tests -main ScriptTest --interp
