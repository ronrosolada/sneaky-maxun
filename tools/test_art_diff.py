#!/usr/bin/env python3
"""Tests for tools/art_diff.py - the numbers must be trustworthy, not plausible.

Run: python3 tools/test_art_diff.py
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

TOOL = Path(__file__).with_name("art_diff.py")


def paint(path: Path, boxes: list[tuple[int, int, int, int, tuple[int, int, int]]]) -> None:
    image = Image.new("RGB", (200, 120), (40, 90, 50))
    for left, top, width, height, colour in boxes:
        for y in range(top, top + height):
            for x in range(left, left + width):
                image.putpixel((x, y), colour)
    image.save(path)


class ArtDiffTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def run_tool(self, before: Path, after: Path, *extra: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run([sys.executable, str(TOOL), str(before), str(after), *extra],
                              capture_output=True, text=True, check=False)

    def test_identical_reports_zero_and_says_so(self) -> None:
        a = self.dir / "a.png"
        paint(a, [])
        b = self.dir / "b.png"
        paint(b, [])
        result = self.run_tool(a, b)
        self.assertEqual(result.returncode, 0)
        self.assertIn("changed    0 px", result.stdout)
        self.assertIn("IDENTICAL", result.stdout)

    def test_single_box_is_counted_and_located(self) -> None:
        a = self.dir / "a.png"
        paint(a, [])
        b = self.dir / "b.png"
        paint(b, [(80, 40, 10, 5, (240, 20, 20))])
        result = self.run_tool(a, b)
        self.assertEqual(result.returncode, 0)
        self.assertIn("changed    50 px", result.stdout)
        # The hotspot is reported in the cell that contains the box.
        self.assertRegex(result.stdout, r"\(\s*80,\s*40\)")

    def test_below_threshold_change_is_ignored(self) -> None:
        a = self.dir / "a.png"
        paint(a, [])
        b = self.dir / "b.png"
        paint(b, [], )
        image = Image.open(b)
        for x in range(10):
            image.putpixel((x, 10), (44, 90, 50))  # +4 on one channel
        image.save(b)
        result = self.run_tool(a, b)
        self.assertIn("changed    0 px", result.stdout)

    def test_size_mismatch_exits_two(self) -> None:
        a = self.dir / "a.png"
        paint(a, [])
        b = self.dir / "b.png"
        Image.new("RGB", (100, 60), (40, 90, 50)).save(b)
        result = self.run_tool(a, b)
        self.assertEqual(result.returncode, 2)
        self.assertIn("sizes differ", result.stderr)

    def test_panel_is_written_when_asked(self) -> None:
        a = self.dir / "a.png"
        paint(a, [])
        b = self.dir / "b.png"
        paint(b, [(100, 60, 12, 12, (250, 250, 250))])
        out = self.dir / "panel"
        result = self.run_tool(a, b, "--out", str(out))
        self.assertEqual(result.returncode, 0)
        self.assertTrue(out.with_suffix(".png").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
