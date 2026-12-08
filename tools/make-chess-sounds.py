#!/usr/bin/env python3
"""Reef Chess sounds: soft glassy clicks and chimes, synthesized (no samples).
Writes <out>/{move,capture,castle,check,win,lose,draw}.wav, 22.05 kHz mono 16-bit, peak 0.5 (headroom)."""
import os, sys, wave
import numpy as np
SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "sounds"
rng = np.random.default_rng(7)

def t(sec): return np.arange(int(SR * sec)) / SR
def bandnoise(sec, lo, hi):
    n = rng.standard_normal(int(SR * sec)); f = np.fft.rfft(n); fr = np.fft.rfftfreq(len(n), 1 / SR)
    f[(fr < lo) | (fr > hi)] = 0; return np.fft.irfft(f, len(n))
def tock(bright=1.0):
    """a piece set down on a glass board: a soft knock with a small glassy ring"""
    x = t(0.16)
    body = np.sin(2 * np.pi * 190 * x) * np.exp(-x * 45)
    ring = 0.35 * bright * np.sin(2 * np.pi * 2350 * x) * np.exp(-x * 60) + 0.2 * bright * np.sin(2 * np.pi * 3720 * x) * np.exp(-x * 80)
    knock = bandnoise(0.16, 700, 2600 * bright) * np.exp(-x * 140) * 0.9
    return body + ring + knock
def bell(freq, sec=0.9, amp=1.0):
    x = t(sec)
    out = np.zeros_like(x)
    for ratio, a, d in ((1, 1, 3.0), (2.0, 0.25, 5), (2.76, 0.12, 7), (5.4, 0.04, 11)):
        out += a * np.sin(2 * np.pi * freq * ratio * x) * np.exp(-x * d)
    return out * amp * np.minimum(1, x / 0.004)
def mix(parts, total):
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        a = int(SR * start); n = min(len(sig), len(out) - a); out[a:a + n] += sig[:n]
    return out
def note(name):
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    return 440 * 2 ** ((names[name[0]] + 12 * (int(name[1]) + 1) - 69) / 12)

sounds = {
    "move": tock(1.0),
    "capture": mix([(0, tock(1.4) * 1.1), (0.035, tock(1.6) * 0.7)], 0.22),
    "castle": mix([(0, tock(0.9)), (0.11, tock(1.0) * 0.9)], 0.3),
    "check": mix([(0, tock(1.0) * 0.6), (0.02, bell(note("E6"), 0.8, 0.8))], 0.85),
    "win": mix([(i * 0.12, bell(note(n), 1.1, 0.8)) for i, n in enumerate(["C5", "E5", "G5", "C6"])], 1.6),
    "lose": mix([(i * 0.18, bell(note(n), 1.1, 0.7)) for i, n in enumerate(["E5", "C5", "A4"])], 1.6),
    "draw": mix([(0, bell(note("G4"), 1.0, 0.7)), (0.2, bell(note("C5"), 1.2, 0.7))], 1.5),
}
os.makedirs(OUT, exist_ok=True)
for name, x in sounds.items():
    x = x / max(1e-9, np.abs(x).max()) * 0.5
    fade = min(len(x), int(SR * 0.02)); x[-fade:] *= np.linspace(1, 0, fade)
    w = wave.open(os.path.join(OUT, name + ".wav"), "w"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x * 32767).astype(np.int16).tobytes()); w.close()
print("wrote", len(sounds), "sounds to", OUT)
