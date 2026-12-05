#!/usr/bin/env python3
"""Repack every sparse Sparrow atlas under assets/images.

Runs tools/repack-atlas.py over all *.xml that have a matching .png, and
reports which ones shrink. Atlases that are already tightly packed are left
alone (the repacker refuses to write when nothing is gained).
"""

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMAGES = os.path.join(ROOT, "assets", "images")
REPACK = os.path.join(ROOT, "tools", "repack-atlas.py")

MAX_SIZE = int(os.environ.get("REPACK_MAX_SIZE", "8192"))
APPLY = "--apply" in sys.argv

xmls = []
for dirpath, _dirnames, filenames in os.walk(IMAGES):
    for fn in filenames:
        if not fn.endswith(".xml"):
            continue
        stem = os.path.join(dirpath, fn)
        png = stem[:-4] + ".png"
        if os.path.exists(png):
            xmls.append(stem)

print(f"found {len(xmls)} atlases with a matching png\n")

total_before = total_after = 0
wins = []

for xml in xmls:
    args = [sys.executable, REPACK, xml, "--max-size", str(MAX_SIZE)]
    if not APPLY:
        args.append("--dry-run")
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0:
        continue
    line_b = line_a = None
    for line in r.stdout.splitlines():
        if "source:" in line:
            line_b = line
        elif "packed:" in line:
            line_a = line
    if not line_b or not line_a:
        continue
    def mb(ln):
        return float(ln.split("(")[1].split("MB")[0])
    b, a = mb(line_b), mb(line_a)
    if a < b:
        wins.append((os.path.relpath(xml, ROOT), b, a))
        total_before += b
        total_after += a

wins.sort(key=lambda t: -(t[1] - t[2]))
print(f"{'atlas':55s} {'before':>9s} {'after':>9s} {'saved':>9s}")
for path, b, a in wins:
    print(f"{path:55s} {b:8.1f}M {a:8.1f}M {b - a:8.1f}M")

print(f"\n{'TOTAL':55s} {total_before:8.1f}M {total_after:8.1f}M "
      f"{total_before - total_after:8.1f}M  ({len(wins)} atlases)")
if not APPLY:
    print("\n(dry run - re-run with --apply to write)")
