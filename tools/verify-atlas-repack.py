#!/usr/bin/env python3
"""Verify every repacked atlas against its git original: frame metadata and
pixel bytes must be identical. Also assert every frame lies inside the PNG.

Usage: python tools/verify-atlas-repack.py <original-rev>
"""
import io
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

from PIL import Image

ORIG_REV = sys.argv[1] if len(sys.argv) > 1 else "1f5f584"


def blob(path):
    return subprocess.run(
        ["git", "cat-file", "blob", f"{ORIG_REV}:{path}"],
        capture_output=True, check=True,
    ).stdout


def main():
    files = subprocess.run(
        ["git", "ls-tree", "-r", "--name-only", ORIG_REV, "--", "assets/images"],
        capture_output=True, text=True, check=True,
    ).stdout.split()

    checked = bad_bounds = bad_meta = bad_pixels = 0
    total_before = total_after = 0

    for f in files:
        if not f.endswith(".xml"):
            continue
        try:
            orig_xml = ET.fromstring(blob(f))
            subs = orig_xml.findall("SubTexture")
            if not subs:
                continue
            img_name = orig_xml.get("imagePath")
            base = f.rsplit("/", 1)[0] + "/" if "/" in f else ""
            orig_png = Image.open(io.BytesIO(blob(base + img_name))).convert("RGBA")
        except Exception:
            continue

        new_xml = ET.parse(f).getroot()
        new_png = Image.open(base + img_name).convert("RGBA")
        total_before += orig_png.width * orig_png.height
        total_after += new_png.width * new_png.height

        nlist = new_xml.findall("SubTexture")
        omap = {s.get("name"): s for s in subs}
        if len(nlist) != len(omap):
            print(f"FRAME COUNT {f}: {len(nlist)} vs {len(omap)}")
            bad_meta += 1
            continue

        checked += 1
        for n in nlist:
            name = n.get("name")
            if name not in omap:
                print(f"NEW FRAME {f}: {name}")
                bad_meta += 1
                continue
            o = omap[name]
            for k in ("width", "height", "frameX", "frameY",
                      "frameWidth", "frameHeight"):
                if o.get(k) != n.get(k):
                    print(f"META {f} {name} {k}: {o.get(k)} -> {n.get(k)}")
                    bad_meta += 1
                    break
            nx, ny = int(n.get("x")), int(n.get("y"))
            nw, nh = int(n.get("width")), int(n.get("height"))
            if nx < 0 or ny < 0 or nx + nw > new_png.width or ny + nh > new_png.height:
                print(f"BOUNDS {f} {name}: ({nx},{ny}) {nw}x{nh} "
                      f"outside {new_png.width}x{new_png.height}")
                bad_bounds += 1
                continue
            ob = (int(o.get("x")), int(o.get("y")),
                  int(o.get("x")) + nw, int(o.get("y")) + nh)
            nb = (nx, ny, nx + nw, ny + nh)
            if orig_png.crop(ob).tobytes() != new_png.crop(nb).tobytes():
                print(f"PIXELS {f} {name}")
                bad_pixels += 1

    print(f"\nchecked       : {checked} atlases (from {ORIG_REV})")
    print(f"bad metadata  : {bad_meta}")
    print(f"out of bounds : {bad_bounds}")
    print(f"pixel diffs   : {bad_pixels}")
    print(f"decoded canvas: {total_before/1048576:.0f} MB -> "
          f"{total_after/1048576:.0f} MB")
    return 0 if not (bad_meta or bad_bounds or bad_pixels) else 1


if __name__ == "__main__":
    sys.exit(main())
