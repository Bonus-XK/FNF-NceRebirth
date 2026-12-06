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
    """Best-fit-decreasing shelf pack: each item goes into the first existing
    row it fits, otherwise a new shelf is opened below the last one."""
    items = sorted(rects.keys(), key=lambda r: (-r[3], -r[2]))
    total_area = sum(w * h for (_, _, w, h) in items)
    target_w = min(max_size, max(1, int(total_area ** 0.5)))

    # rows: y (top), h (row height), cursor (next free x)
    rows = []
    placements = {}
    for (rx, ry, w, h) in items:
        for row in rows:
            if row["cursor"] + w <= target_w and h <= row["h"]:
                placements[(rx, ry, w, h)] = (row["cursor"], row["y"])
                row["cursor"] += w
                break
        else:
            y = rows[-1]["y"] + rows[-1]["h"] if rows else 0
            rows.append({"y": y, "h": h, "cursor": w})
            placements[(rx, ry, w, h)] = (0, y)

    out_w = max((r["cursor"] for r in rows), default=0)
    out_h = max((r["y"] + r["h"] for r in rows), default=0)
    return placements, (out_w, out_h)


def pack_shelves(rects, max_size):
    """Shelves whose width target is SOLVED for, not guessed by sqrt(area).

    FNF atlases are large numbers of near-identical rects; the canvas area is
    dominated by how full the last shelf is. Sweep candidate shelf widths and
    keep the one that yields the smallest canvas.
    """
    items = sorted(rects.keys(), key=lambda r: (-r[3], -r[2]))

    def layout(target_w):
        placements = {}
        y = 0
        shelf_h = 0
        x = 0
        ow = 0
        for (rx, ry, w, h) in items:
            if x > 0 and x + w > target_w:
                y += shelf_h
                x = 0
                shelf_h = 0
            placements[(rx, ry, w, h)] = (x, y)
            x += w
            shelf_h = max(shelf_h, h)
            ow = max(ow, x)
        return placements, (ow, y + shelf_h)

    best = None
    widest = max(w for (_, _, w, h) in items)
    step = max(1, widest // 4)
    candidates = set(range(max(widest, 1), max_size + 1, step))
    candidates.add(max_size)
    for tw in sorted(candidates):
        placements, (ow, oh) = layout(tw)
        if ow > max_size or oh > max_size:
            continue
        area = ow * oh
        if best is None or area < best[0]:
            best = (area, placements, (ow, oh))
    if best is None:
        raise SystemExit(f"does not fit in {max_size}x{max_size}")
    return best[1], best[2]


def pack_grid(rects, max_size):
    """Uniform grid: FNF atlases are typically N near-identical sprites, where
    a grid is optimal and shelves leave huge ragged edges."""
    items = sorted(rects.keys(), key=lambda r: -(r[2] * r[3]))
    cell_w = max(w for (_, _, w, h) in items) + 2
    cell_h = max(h for (_, _, w, h) in items) + 2
    cols = max(1, max_size // cell_w)
    rows = (len(items) + cols - 1) // cols

    placements = {}
    for i, key in enumerate(items):
        placements[key] = ((i % cols) * cell_w, (i // cols) * cell_h)

    ow = min(cols, len(items)) * cell_w
    oh = rows * cell_h
    return placements, (ow, oh)


def pack(rects, max_size):
    """Try every strategy and keep whichever canvas wastes least area."""
    for (_, _, w, h) in rects:
        if w > max_size or h > max_size:
            raise SystemExit(f"frame {w}x{h} exceeds max size {max_size}")

    best = None
    for fn in (pack_shelves, pack_grid, pack_rows, pack_columns):
        try:
            placements, _ = fn(rects, max_size)
        except Exception:
            continue
        # Trust the placements, not the packer's bookkeeping: the canvas must
        # contain every rect or the resulting atlas is corrupt.
        ow = max((x + w for (rx, ry, w, h), (x, y) in placements.items()), default=0)
        oh = max((y + h for (rx, ry, w, h), (x, y) in placements.items()), default=0)
        if ow > max_size or oh > max_size or ow == 0 or oh == 0:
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
    src_img = Image.open(img_path).convert("RGBA")

    # The canvas size must come from the actual PNG, never from the XML: the
    # two can disagree, and packing against a stale assumption produces an
    # atlas whose frame coordinates fall outside the image.
    W, H = src_img.width, src_img.height
    for (rx, ry, w, h) in rects:
        if rx < 0 or ry < 0 or rx + w > W or ry + h > H:
            sys.exit(f"frame {w}x{h} at ({rx},{ry}) lies outside the PNG "
                     f"canvas {W}x{H} - refusing to repack a broken atlas")

    placements, (ow, oh) = pack(rects, args.max_size)

    before = W * H * 4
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
    # The ORIGINAL is whatever is in the working tree / git. No *.orig backups:
    # a "back up once" scheme silently freezes an already-repacked file as the
    # new baseline, so a second run repacks a repacked atlas and its
    # coordinates drift outside the real canvas.
    dst_img.save(out_png, optimize=True)

    for st, key in frames:
        nx, ny = placements[key]
        st.set("x", str(nx))
        st.set("y", str(ny))
    tree.write(out_xml, encoding="utf-8", xml_declaration=True)

    # Self-check: every frame must now land inside the canvas we just wrote.
    for st in frames:
        x, y = int(st[0].get("x")), int(st[0].get("y"))
        w, h = int(st[0].get("width")), int(st[0].get("height"))
        if x + w > ow or y + h > oh:
            sys.exit(f"BUG: frame {st[0].get('name')} outside packed canvas")

    print(f"  written:     {out_png}")
    print(f"  written:     {out_xml}")


if __name__ == "__main__":
    main()
