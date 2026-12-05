#!/usr/bin/env python3
"""NovaComet Rebirth - sparrow atlas repacker.

Re-packs an Adobe Animate / Sparrow atlas without changing any frame's pixel
data, so no visual change is possible. Only the wasted padding disappears.

Why: FNF's shipped atlases are 8192x8192 canvases that are often <70% used, and
many animations reuse the SAME rect (Adobe Animate emits one SubTexture per
frame even when consecutive frames are pixel-identical). A 8192x8192 RGBA
texture costs 256 MB decoded on the CPU side and again on the GPU; the PNG on
disk is ~5 MB. Shrinking the canvas is therefore the single biggest memory win
available without touching art.

Usage:
    python tools/repack-atlas.py <atlas.xml> [--max-size 4096] [--out DIR]

The script writes <name>.png / <name>.xml into --out (default: the source dir,
with the originals backed up as *.orig). It refuses to run if the result would
not fit, rather than silently degrading.

Guarantees:
  - Frame names, frameX/frameY/frameWidth/frameHeight and width/height are
    preserved verbatim; only x/y change.
  - Pixel-identical regions keep sharing one rect (frame references still
    collapse, exactly like before).
"""

import argparse
import os
import sys
import xml.etree.ElementTree as ET

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow is required: pip install pillow")


def collect(atlas):
    """Return (frames, rects) where frames maps name -> rect key."""
    frames = []          # list of SubTexture elements (in order)
    rects = {}           # (x,y,w,h) -> instance index
    for st in atlas.findall("SubTexture"):
        key = (int(st.get("x")), int(st.get("y")),
               int(st.get("width")), int(st.get("height")))
        rects.setdefault(key, st)
        frames.append((st, key))
    return frames, rects


def pack_columns(rects, max_size):
    items = sorted(rects.keys(), key=lambda r: (-r[2], -r[3]))
    total_area = sum(w * h for (_, _, w, h) in items)
    target_h = min(max_size, max(1, int(total_area ** 0.5)))
    placements = {}
    x = y = col_w = 0
    for (rx, ry, w, h) in items:
        if y > 0 and y + h > target_h:
            x += col_w
            y = 0
            col_w = 0
        placements[(rx, ry, w, h)] = (x, y)
        y += h
        col_w = max(col_w, w)
    return placements, (x + col_w, y)


def pack_rows(rects, max_size):
    """Best-fit-decreasing shelf pack: rows are opened near `target_w`, and
    each item goes into the first row it fits rather than a fixed stripe."""
    items = sorted(rects.keys(), key=lambda r: (-r[3], -r[2]))
    total_area = sum(w * h for (_, _, w, h) in items)
    target_w = min(max_size, max(1, int(total_area ** 0.5)))

    # rows: [y, height, cursor_x]
    rows = []
    placements = {}
    for (rx, ry, w, h) in items:
        placed = False
        for row in rows:
            if row["w"] + w <= target_w and h <= row["h"]:
                placements[(rx, ry, w, h)] = (row["w"], row["y"])
                row["w"] += w
                placed = True
                break
        if placed:
            continue
        # new shelf directly below the last one
        y = rows[-1]["y"] + rows[-1]["h"] if rows else 0
        rows.append({"y": y, "h": h, "w": w})
        placements[(rx, ry, w, h)] = (0, y)

    out_w = max((r["w"] for r in rows), default=0)
    out_h = max((r["y"] + r["h"] for r in rows), default=0)
    return placements, (out_w, out_h)


def pack(rects, max_size):
    """Try both orientations and keep whichever fits / wastes least area."""
    for (_, _, w, h) in rects:
        if w > max_size or h > max_size:
            raise SystemExit(f"frame {w}x{h} exceeds max size {max_size}")

    best = None
    for fn in (pack_rows, pack_columns):
        try:
            placements, (ow, oh) = fn(rects, max_size)
        except Exception:
            continue
        if ow > max_size or oh > max_size:
            continue
        area = ow * oh
        if best is None or area < best[0]:
            best = (area, placements, (ow, oh))

    if best is None:
        raise SystemExit(
            f"does not fit in {max_size}x{max_size}; raise --max-size")
    return best[1], best[2]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("atlas")
    ap.add_argument("--max-size", type=int, default=4096)
    ap.add_argument("--out", default=None)
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    src = args.atlas
    base_dir = os.path.dirname(os.path.abspath(src))
    out_dir = args.out or base_dir

    tree = ET.parse(src)
    atlas = tree.getroot()
    img_name = atlas.get("imagePath")
    img_path = os.path.join(base_dir, img_name)

    if not os.path.exists(img_path):
        sys.exit(f"atlas image not found: {img_path}")

    frames, rects = collect(atlas)
    placements, (ow, oh) = pack(rects, args.max_size)

    src_img = Image.open(img_path).convert("RGBA")
    before = src_img.width * src_img.height * 4
    after = ow * oh * 4

    print(f"{os.path.basename(src)}")
    print(f"  frames:      {len(frames)}  ({len(rects)} unique rects)")
    print(f"  source:      {src_img.width}x{src_img.height}  "
          f"({before / 1048576:.1f} MB RGBA)")
    print(f"  packed:      {ow}x{oh}  ({after / 1048576:.1f} MB RGBA)")
    if before > 0:
        print(f"  saving:      {(before - after) / 1048576:.1f} MB "
              f"({100 - after / before * 100:.1f}%)")

    if args.dry_run:
        return

    if after >= before:
        print("  nothing to gain - not writing")
        return

    dst_img = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
    for key, (nx, ny) in placements.items():
        rx, ry, w, h = key
        dst_img.paste(src_img.crop((rx, ry, rx + w, ry + h)), (nx, ny))

    out_png = os.path.join(out_dir, img_name)
    out_xml = os.path.join(out_dir, os.path.basename(src))
    bak_png = out_png + ".orig"
    bak_xml = out_xml + ".orig"
    if not os.path.exists(bak_png):
        os.replace(out_png, bak_png)
        os.replace(out_xml, bak_xml)

    dst_img.save(out_png, optimize=True)

    for st, key in frames:
        nx, ny = placements[key]
        st.set("x", str(nx))
        st.set("y", str(ny))
    tree.write(out_xml, encoding="utf-8", xml_declaration=True)
    print(f"  written:     {out_png}")
    print(f"  written:     {out_xml}")


if __name__ == "__main__":
    main()
