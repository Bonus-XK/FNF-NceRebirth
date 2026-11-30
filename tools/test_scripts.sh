#!/usr/bin/env bash
# Sanity tests for the script layer (Lua dialect + hscript-meteoric runtime).
# Exits non-zero on failure, so it can be wired into CI or pre-commit later.
set -e
cd "$(dirname "$0")/.."
# HAXELIB_PATH 优先用项目本地 .haxelib（CI 与本地构建一致）；没有时回退
# tools/env.sh 的工具链设置（本地开发用）。
if [ -d "$PWD/.haxelib" ]; then
  export HAXELIB_PATH="$PWD/.haxelib"
  export PATH="$PWD/tools/haxe:$PWD/tools/neko:$PATH"
  export NEKOPATH="${NEKOPATH:-$PWD/tools/neko}"
else
  source tools/env.sh >/dev/null 2>&1
fi
haxe -lib hscript-meteoric -cp source -cp tests -main ScriptTest --interp
