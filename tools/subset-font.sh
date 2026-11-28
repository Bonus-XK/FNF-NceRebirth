#!/usr/bin/env bash
# NovaComet Rebirth - regenerate the Chinese UI font subset.
#
# The UI only ever draws a few hundred distinct CJK characters. Shipping the
# full CJK font costs ~34 MB (and ~16 MB for the old Noto Sans SC regular);
# subsetting drops it to a few hundred KB with identical rendering.
#
# Usage:  bash tools/subset-font.sh
# Requires: python3 + fonttools  (pip install fonttools brotli)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SRC_URL="https://raw.githubusercontent.com/googlefonts/noto-cjk/main/Sans/Variable/TTF/NotoSansCJKsc-VF.ttf"
SRC_TMP="/tmp/NotoSansCJKsc-VF.ttf"
OUT="assets/fonts/NotoSansSC-Medium.ttf"
WGHT=500   # Medium: crisper at UI sizes than Regular, still readable

if [ ! -f "$SRC_TMP" ]; then
  echo "Downloading Noto Sans CJK SC variable font (~34 MB)..."
  curl -sL --fail -o "$SRC_TMP" "$SRC_URL"
fi

python3 - "$SRC_TMP" "$OUT" "$WGHT" <<'PY'
import sys, os
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools import subset

src, out, wght = sys.argv[1], sys.argv[2], int(sys.argv[3])

# Collect every CJK char that appears in Haxe sources (UI strings live there)
chars, cjk = set(), 0
for base, _, files in os.walk('source'):
    for fn in files:
        if not fn.endswith('.hx'):
            continue
        for ch in open(os.path.join(base, fn), encoding='utf-8', errors='ignore').read():
            if '\u4e00' <= ch <= '\u9fff' or '\u3000' <= ch <= '\u303f':
                chars.add(ch)
# include ASCII + common CJK punctuation so UI text always renders
text = ''.join(sorted(chars)) + ''.join(chr(c) for c in range(0x20, 0x7f)) + '、。「」『』（）：；，。！？…—～·'

f = TTFont(src)
inst = instantiateVariableFont(f, {'wght': wght})
cmap = inst.getBestCmap()
keep = {ord(c) for c in text if ord(c) in cmap}

opts = subset.Options()
opts.layout_features = ['*']
opts.name_IDs = ['*']
opts.notdef_outline = True
sub = subset.Subsetter(options=opts)
sub.populate(unicodes=keep)
sub.subset(inst)

# normalise the name table so the weight reads correctly in tools
fam, style = 'Noto Sans CJK SC', 'Medium' if wght >= 500 else 'Regular'
for rec in inst['name'].names:
    if rec.nameID == 1: rec.string = fam
    elif rec.nameID == 2: rec.string = style
    elif rec.nameID == 4: rec.string = f'{fam} {style}'
    elif rec.nameID == 6: rec.string = f'NotoSansCJKsc-{style}'
    elif rec.nameID == 16: rec.string = fam
    elif rec.nameID == 17: rec.string = style

inst.save(out)
print(f'wrote {out}: {len(keep)} glyphs, {os.path.getsize(out)/1024:.0f} KB')
PY
