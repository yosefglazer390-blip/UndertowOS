#!/usr/bin/env python3
"""Tide Pool sounds, made from scratch (no samples).
Usage: make-arcade-sounds.py OUTDIR
Writes OUTDIR/<name>.wav, 22.05 kHz mono 16-bit, peak about 0.5."""
import math, os, random, sys, wave, struct

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
random.seed(7)


def env(i, n, a=0.005, r=None):
    t = i / SR
    d = n / SR
    r = d if r is None else r
    att = min(1.0, t / a) if a > 0 else 1.0
    rel = max(0.0, 1 - max(0.0, t - (d - r)) / r) if r > 0 else 1.0
    return att * rel


def tone(f0, f1, dur, wave_="sine", vol=0.5, curve=1.0):
    n = int(SR * dur)
    out, ph = [], 0.0
    for i in range(n):
        k = (i / n) ** curve
        f = f0 * (f1 / f0) ** k
        ph += 2 * math.pi * f / SR
        if wave_ == "sine":
            v = math.sin(ph)
        elif wave_ == "tri":
            v = 2 / math.pi * math.asin(math.sin(ph))
        elif wave_ == "square":
            v = 0.6 if math.sin(ph) > 0 else -0.6
        else:
            v = ((ph / math.pi) % 2) - 1
        out.append(v * vol * env(i, n))
    return out


def noise(dur, vol=0.5, lp=0.2, decay=4.0):
    n = int(SR * dur)
    out, y = [], 0.0
    for i in range(n):
        y += (random.uniform(-1, 1) - y) * lp
        out.append(y * vol * math.exp(-decay * i / n) * min(1, i / (SR * 0.003)))
    return out


def mixl(*parts):
    n = max(len(p) for off, p in parts for p in [p] if True) if False else 0
    total = max(off + len(p) for off, p in parts)
    out = [0.0] * total
    for off, p in parts:
        for i, v in enumerate(p):
            out[off + i] += v
    return out


def at(sec):
    return int(sec * SR)


def notes(seq, step, dur, wave_="sine", vol=0.35):
    return mixl(*[(at(i * step), tone(f, f, dur, wave_, vol)) for i, f in enumerate(seq)])


S = {
    "click": tone(1400, 900, 0.035, "tri", 0.35),
    "tick": tone(1800, 1500, 0.025, "sine", 0.25),
    "slide": mixl((0, noise(0.08, 0.35, 0.35, 6)), (0, tone(500, 380, 0.07, "tri", 0.18))),
    "pop": mixl((0, tone(420, 1100, 0.07, "sine", 0.5)), (at(0.02), tone(900, 1500, 0.05, "sine", 0.2))),
    "move": tone(300, 520, 0.06, "tri", 0.3),
    "rotate": tone(700, 1050, 0.05, "tri", 0.25),
    "drop": mixl((0, tone(260, 110, 0.12, "sine", 0.6)), (0, noise(0.06, 0.25, 0.25, 8))),
    "flag": mixl((0, tone(880, 1320, 0.05, "tri", 0.3)), (at(0.05), tone(1320, 1320, 0.06, "sine", 0.25))),
    "line": notes([660, 880, 1100], 0.05, 0.12, "tri", 0.35),
    "bigline": notes([523, 659, 784, 1047, 1319], 0.055, 0.16, "tri", 0.33),
    "levelup": notes([784, 988, 1175, 1568], 0.07, 0.14, "square", 0.22),
    "boom": mixl((0, noise(1.1, 0.95, 0.05, 3.2)), (0, tone(110, 30, 0.9, "sine", 0.7))),
    "win": notes([523, 659, 784, 1047, 784, 1047], 0.09, 0.22, "tri", 0.32),
    "lose": notes([440, 392, 349, 262], 0.16, 0.3, "tri", 0.3),
}


def write(name, data):
    peak = max(1e-6, max(abs(v) for v in data))
    k = 0.5 / peak
    w = wave.open(os.path.join(OUT, name + ".wav"), "w")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in data))
    w.close()


os.makedirs(OUT, exist_ok=True)
for name, data in S.items():
    write(name, data)
print("wrote", len(S), "sounds to", OUT)
