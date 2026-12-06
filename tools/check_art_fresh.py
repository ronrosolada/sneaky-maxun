#!/usr/bin/env python3
"""Fail the build when the committed art no longer matches the committed source.

The park art is generated (assets/source/park.py -> build.py -> assets/pilot/**).
Nothing regenerated it automatically, so committed PNGs drifted from committed
source and every rebuild produced unexplained churn in git status. This check
regenerates and compares hashes, so drift is a build failure instead of a
mystery.
"""

from __future__ import annotations

import hashlib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "source"
ART = ROOT / "assets" / "pilot"


def digest(root: Path) -> dict[str, str]:
    return {
        str(p.relative_to(root)): hashlib.md5(p.read_bytes()).hexdigest()
        for p in sorted(root.rglob("*.png"))
    }


def snapshot(root: Path) -> dict[str, bytes]:
    return {str(p.relative_to(root)): p.read_bytes() for p in sorted(root.rglob("*.png"))}


def restore(root: Path, saved: dict[str, bytes]) -> None:
    """Leave the tree exactly as it was found: a failed check must not rewrite art."""
    for rel, data in saved.items():
        path = root / rel
        if path.read_bytes() != data:
            path.write_bytes(data)


def main() -> int:
    before = digest(ART)
    original = snapshot(ART)
    result = subprocess.run(
        [sys.executable, "-B", "build.py"], cwd=SOURCE, capture_output=True, text=True
    )
    if result.returncode != 0:
        print("art check: build.py failed", file=sys.stderr)
        print(result.stderr.strip(), file=sys.stderr)
        return 1
    after = digest(ART)

    changed = sorted(k for k in after if before.get(k) != after[k])
    added = sorted(set(after) - set(before))
    removed = sorted(set(before) - set(after))

    if not (changed or added or removed):
        print(f"art check: {len(after)} sprites match their source")
        return 0

    restore(ART, original)

    print("art check: committed art has drifted from assets/source", file=sys.stderr)
    for path in changed:
        print(f"  stale:   {path}", file=sys.stderr)
    for path in added:
        print(f"  missing: {path}", file=sys.stderr)
    for path in removed:
        print(f"  orphan:  {path}", file=sys.stderr)
    print("run `cd assets/source && python3 -B build.py` and commit the result", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
