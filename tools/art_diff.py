#!/usr/bin/env python3
"""Compare two frozen captures and report exactly what changed.

Reviewing art by eye across two full screenshots is slow and imprecise. With
`--fixed-fps 60 --freeze` a capture is reproducible, so a before/after pair
differs ONLY where the change is. This tool turns that pair into numbers plus a
side-by-side crop, so a reviewer looks at the changed region instead of hunting
for it.

    python3 tools/art_diff.py BEFORE.png AFTER.png
    python3 tools/art_diff.py BEFORE.png AFTER.png --out build/offscreen/diff

Exit codes: 0 = compared, 2 = the two images differ in size (almost always one
capture taken without --fixed-fps/--freeze).
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

try:
    from PIL import Image, ImageChops, ImageDraw
except ImportError:  # pragma: no cover
    sys.exit("Pillow is required: python3 -m pip install pillow")

THRESHOLD = 8  # per-channel; below this is PNG rounding, not a change
CELL = 40


def load(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB")


def changed_mask(diff: Image.Image) -> Image.Image:
    """255 where any channel moved more than THRESHOLD, else 0."""
    # A lookup table rather than a lambda: PIL's stub types the callable form
    # loosely, and this is also the faster path.
    lut = [0] * (THRESHOLD + 1) + [255] * (255 - THRESHOLD)
    return diff.convert("L").point(lut)


def changed_pixels(mask: Image.Image) -> int:
    return mask.histogram()[255]


def peak_delta(diff: Image.Image) -> int:
    """Largest single-channel difference anywhere in the frame."""
    bounds: list[int] = []
    for channel in diff.getextrema():
        if isinstance(channel, tuple):
            bounds.append(int(channel[1]))
    return max(bounds)


def hotspots(mask: Image.Image, size: int = CELL) -> list[tuple[int, int, int]]:
    """Changed-pixel count per cell, biggest first."""
    width, height = mask.size
    cells: list[tuple[int, int, int]] = []
    for top in range(0, height, size):
        for left in range(0, width, size):
            cell = mask.crop((left, top, min(left + size, width), min(top + size, height)))
            count = cell.histogram()[255]
            if count:
                cells.append((count, left, top))
    cells.sort(reverse=True)
    return cells


def write_panel(before: Image.Image, after: Image.Image, at: tuple[int, int],
                target: Path) -> Path:
    """Side-by-side crop around the biggest hotspot."""
    left, top = at
    box = (max(0, left - 120), max(0, top - 120),
           min(before.size[0], left + 160), min(before.size[1], top + 160))
    crop_before, crop_after = before.crop(box), after.crop(box)
    panel = Image.new("RGB", (crop_before.width * 2 + 12, crop_before.height + 24), (24, 24, 24))
    panel.paste(crop_before, (0, 24))
    panel.paste(crop_after, (crop_before.width + 12, 24))
    draw = ImageDraw.Draw(panel)
    draw.text((4, 6), "BEFORE", fill=(230, 230, 230))
    draw.text((crop_before.width + 16, 6), "AFTER", fill=(230, 230, 230))
    path = target.with_suffix(".png")
    path.parent.mkdir(parents=True, exist_ok=True)
    panel.save(path)
    return path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--out", type=Path, help="write a side-by-side crop here (no extension)")
    parser.add_argument("--top", type=int, default=6, help="hotspots to report")
    args = parser.parse_args()

    before, after = load(args.before), load(args.after)
    if before.size != after.size:
        print(f"FAIL: sizes differ {before.size} vs {after.size} - "
              "re-capture both with --fixed-fps 60 --freeze", file=sys.stderr)
        return 2

    diff = ImageChops.difference(before, after)
    mask = changed_mask(diff)
    changed = changed_pixels(mask)
    total = before.size[0] * before.size[1]
    peak = peak_delta(diff)

    print(f"size       {before.size[0]}x{before.size[1]}")
    print(f"changed    {changed} px ({changed / total * 100:.3f}% of frame)")
    print(f"peak delta {peak}/255")

    if changed == 0:
        print("result     IDENTICAL - the change did not reach the rendered frame")
        return 0

    cells = hotspots(mask)
    print(f"hotspots   {len(cells)} cells with change ({CELL}px grid), largest first:")
    for count, left, top in cells[: args.top]:
        print(f"           ({left:4d},{top:4d})  {count:4d} px")

    if args.out and cells:
        print(f"panel      {write_panel(before, after, (cells[0][1], cells[0][2]), args.out)}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
