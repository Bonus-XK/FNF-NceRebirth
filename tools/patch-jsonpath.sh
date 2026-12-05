#!/usr/bin/env bash
# Patch jsonpath 1.1.0 for thx.core >= 0.44 (which removed Arrays.containsExact).
# Applied automatically after haxelib install; safe to re-run.
set -e
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
F="$ROOT/tools/haxelib/jsonpath/1,1,0/json/util/ArrayUtil.hx"

if [ ! -f "$F" ]; then
  echo "jsonpath not installed, skipping patch"
  exit 0
fi

if grep -q "Patched for NovaComet Rebirth" "$F"; then
  echo "jsonpath patch already applied"
  exit 0
fi

python3 - "$F" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
helper = '''class ArrayUtil
{
\t// Patched for NovaComet Rebirth: thx.core 0.44 removed Arrays.containsExact.
\t// Local equivalent keeps jsonpath 1.1.0 working with the latest thx.core.
\t	static function containsExact<T>(arr:Array<T>, item:T):Bool
\t{
\t\tfor (x in arr)
\t\t\tif (thx.Dynamics.equals(x, item)) return true;
\t\treturn false;
\t}

'''
s = s.replace("class ArrayUtil\n{\n", helper, 1)
s = s.replace("thx.Arrays.containsExact(subtract, item, thx.Dynamics.equals)", "containsExact(subtract, item)")
s = s.replace("thx.Arrays.containsExact(b, element, thx.Dynamics.equals)", "containsExact(b, element)")
s = s.replace("thx.Arrays.containsExact(a, element, thx.Dynamics.equals)", "containsExact(a, element)")
s = s.replace("thx.Arrays.containsExact(intersect, item, thx.Dynamics.equals)", "containsExact(intersect, item)")
open(p, "w", encoding="utf-8").write(s)
PY
echo "jsonpath patched for thx.core 0.44+"
