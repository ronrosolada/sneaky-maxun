#!/usr/bin/env python3
"""Synthesise the game's four sound cues as small mono WAVs.

Everything here is generated from scratch with sine partials and shaped noise:
no samples, no third-party audio. Run from the repo root:

    python3 -B tools/make_audio.py

Outputs 22050 Hz / 16-bit mono WAVs under assets/audio/.
"""
from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def _env(n: int, attack: float, decay: float) -> np.ndarray:
    """Attack then exponential decay, both in seconds."""
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    d = np.exp(-t / max(decay, 1e-4))
    return a * d


def _tone(freq: float, dur: float, amp: float, partials=(1.0, 0.5, 0.25)) -> np.ndarray:
    n = int(RATE * dur)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for i, p in enumerate(partials):
        if p <= 0.0:
            continue
        # Higher partials decay faster, which is what makes a bell read as a bell.
        out += p * np.sin(2.0 * math.pi * freq * (i + 1) * t) * _env(n, 0.004, 0.16 / (i + 1))
    return out * amp


def _noise(dur: float, amp: float, cutoff: float = 0.35) -> np.ndarray:
    n = int(RATE * dur)
    rng = np.random.default_rng(7)
    # One-pole low pass, then a second pass to soften the hiss into a thud/rustle.
    x = rng.uniform(-1.0, 1.0, n)
    y = np.zeros(n)
    prev = 0.0
    for i in range(n):
        prev += cutoff * (x[i] - prev)
        y[i] = prev
    prev = 0.0
    for i in range(n):
        prev += cutoff * (y[i] - prev)
        y[i] = prev
    return y * _env(n, 0.002, dur * 0.35) * amp


def _sweep(f0: float, f1: float, dur: float, amp: float) -> np.ndarray:
    n = int(RATE * dur)
    t = np.arange(n) / RATE
    freq = np.linspace(f0, f1, n)
    phase = 2.0 * math.pi * np.cumsum(freq) / RATE
    return np.sin(phase) * _env(n, 0.006, dur * 0.30) * amp


def _mix(*parts: np.ndarray) -> np.ndarray:
    """Sum signals of different lengths without broadcasting errors."""
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for part in parts:
        out[: len(part)] += part
    return out


def _write(name: str, samples: np.ndarray, out: Path | None = None, target_rms: float = 0.20) -> None:
    # Resolved at call time: default arguments are bound once, and --check
    # redirects OUT to a temp dir.
    out = OUT if out is None else out
    out.mkdir(parents=True, exist_ok=True)
    # Match perceived level, not peak: a warning and a reward that peak at the
    # same value still sit 6 dB apart if one is a dense burst and the other a
    # single decaying bell. Target RMS per cue, then ride the peak limiter.
    rms = float(np.sqrt(np.mean(samples ** 2))) or 1.0
    samples = samples * (target_rms / rms)
    peak = float(np.max(np.abs(samples))) or 1.0
    if peak > 0.95:
        samples = samples * (0.95 / peak)
    data = (samples * 32767).astype("<i2")
    with wave.open(str(out / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print(f"{name}: {len(data) / RATE:.2f}s")


def main() -> None:
    # Picking up an acorn: two bright bell tones a fifth apart, the second late.
    pickup = _mix(_tone(1180.0, 0.30, 0.55), np.concatenate(
        [np.zeros(int(RATE * 0.07)), _tone(1770.0, 0.34, 0.42)]))
    _write("pickup.wav", pickup, target_rms=0.20)

    # A ranger starting to notice you: two short rising pulses, deliberately
    # plain so it reads as a warning rather than a melody.
    alert = np.concatenate([
        _tone(520.0, 0.10, 0.34, partials=(1.0, 0.35)),
        np.zeros(int(RATE * 0.03)),
        _tone(660.0, 0.13, 0.34, partials=(1.0, 0.35)),
    ])
    # The one cue that is allowed to sit forward: a warning must cut through.
    _write("alert.wav", alert, target_rms=0.26)

    # Caught: a soft low thud with a breath of noise. Not punishing.
    caught = _mix(_sweep(120.0, 62.0, 0.40, 0.85), _noise(0.40, 0.22))
    _write("caught.wav", caught, target_rms=0.22)

    # Escape: three bell notes walking up, the only outright happy sound.
    escape = np.zeros(int(RATE * 0.95))
    for i, (freq, at) in enumerate([(784.0, 0.00), (988.0, 0.13), (1319.0, 0.26)]):
        note = _tone(freq, 0.55 - at, 0.5 - i * 0.06)
        start = int(RATE * at)
        escape[start:start + len(note)] += note[: len(escape) - start]
    # The reward: as present as the warning, because it is the point of the run.
    _write("escape.wav", escape, target_rms=0.24)


def check() -> int:
    """Fail if assets/audio has drifted from what this script produces."""
    import tempfile

    with tempfile.TemporaryDirectory() as tmp:
        global OUT
        real = OUT
        OUT = Path(tmp)
        main()
        OUT = real
        bad = []
        for name in sorted(p.name for p in OUT.glob("*.wav")):
            if (Path(tmp) / name).read_bytes() != (OUT / name).read_bytes():
                bad.append(name)
            # Band check: rebuilding with a stray gain is as breaking as a gain
            # that changes, and this one is judged by ear only once, later.
            with wave.open(str(OUT / name)) as w:
                a = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float) / 32768
            rms = float(np.sqrt(np.mean(a ** 2)))
            peak = float(np.max(np.abs(a)))
            if not 0.17 <= rms <= 0.29 or peak > 0.95:
                bad.append(f"{name} rms={rms:.2f} peak={peak:.2f}")
    if bad:
        print("audio drift: " + ", ".join(bad))
        return 1
    print("audio check: 4 cues match their source")
    return 0


if __name__ == "__main__":
    import sys

    if "--check" in sys.argv:
        raise SystemExit(check())
    main()
