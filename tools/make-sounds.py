#!/usr/bin/env python3
"""Synthesise Undertow's sound theme: glassy chimes, water drops and bubbles.

Writes a freedesktop sound theme to usr/share/sounds/veil/ (Ogg Vorbis).
Run from the repo root:  python3 tools/make-sounds.py
Needs: Python 3, numpy, ffmpeg (for Ogg encoding).
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "config/includes.chroot/usr/share/sounds/veil"
SR = 48000
rng = np.random.default_rng(3)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def bell(freq, dur=1.6, amp=0.5):
    """Glass/bell tone: inharmonic partials with different decays."""
    x = t(dur)
    out = np.zeros_like(x)
    for ratio, a, decay in [(1.0, 1.0, 2.2), (2.76, 0.45, 4.5), (5.40, 0.22, 8.0), (8.93, 0.10, 12.0)]:
        out += a * np.sin(2 * np.pi * freq * ratio * x) * np.exp(-decay * x)
    attack = np.minimum(1, x / 0.004)
    return amp * out * attack / 1.8


def drop(f0=1300, f1=520, dur=0.22, amp=0.6):
    """Water drop: fast downward pitch glide with a quick decay."""
    x = t(dur)
    f = f1 + (f0 - f1) * np.exp(-x * 38)
    phase = 2 * np.pi * np.cumsum(f) / SR
    return amp * np.sin(phase) * np.exp(-x * 18) * np.minimum(1, x / 0.002)


def bubble(f0=350, f1=900, dur=0.18, amp=0.5):
    """Bubble: upward glide (or downward if f1 < f0)."""
    x = t(dur)
    f = f0 + (f1 - f0) * (x / dur) ** 0.6
    phase = 2 * np.pi * np.cumsum(f) / SR
    return amp * np.sin(phase) * np.sin(np.pi * x / dur) ** 1.5


def place(buf, sig, at):
    i = int(at * SR)
    end = min(len(buf), i + len(sig))
    buf[i:end] += sig[: end - i]
    return buf


def reverb(sig, length=1.2, mix=0.25):
    """Cheap reverb: convolve with decaying noise."""
    ir_t = t(length)
    ir = rng.normal(0, 1, len(ir_t)) * np.exp(-ir_t * 5)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet = np.convolve(sig, ir)[: len(sig) + len(ir) - 1]
    dry = np.concatenate([sig, np.zeros(len(ir) - 1)])
    return dry * (1 - mix) + wet * mix


def stereo(sig, width=0.003):
    """Tiny delay between channels for a wider sound."""
    d = int(width * SR)
    left = np.concatenate([sig, np.zeros(d)])
    right = np.concatenate([np.zeros(d), sig])
    return np.stack([left, right], axis=1)


def finish(sig, rev=0.25):
    sig = reverb(sig, mix=rev) if rev else sig
    sig = sig / max(1e-9, np.max(np.abs(sig))) * 0.8
    # fade the tail to silence
    n = min(len(sig), int(0.25 * SR))
    sig[-n:] *= np.linspace(1, 0, n)
    return stereo(sig)


def silence(sec):
    return np.zeros(int(SR * sec))


# Notes (Hz)
C5, D5, E5, G5, A5, B5, C6, D6, E6, G6 = 523.25, 587.33, 659.25, 783.99, 880.0, 987.77, 1046.5, 1174.66, 1318.5, 1567.98

SOUNDS = {}

s = silence(3.2)
for i, n in enumerate([C5, G5, B5, D6, G6]):
    place(s, bell(n, 2.4, 0.5 - i * 0.05), 0.16 * i)
place(s, bell(C5 / 2, 2.6, 0.25), 0.0)
SOUNDS["desktop-login"] = finish(s, 0.35)
SOUNDS["service-login"] = SOUNDS["desktop-login"]

s = silence(2.4)
for i, n in enumerate([G6, D6, B5, G5]):
    place(s, bell(n, 1.8, 0.45), 0.14 * i)
SOUNDS["desktop-logout"] = finish(s, 0.35)
SOUNDS["service-logout"] = SOUNDS["desktop-logout"]

s = silence(0.6)
place(s, drop(1400, 600), 0.0)
place(s, drop(1900, 900, amp=0.35), 0.09)
SOUNDS["message-new-instant"] = finish(s, 0.2)
SOUNDS["message"] = SOUNDS["message-new-instant"]
SOUNDS["dialog-information"] = finish(np.concatenate([drop(1200, 560), silence(0.3)]), 0.2)

s = silence(1.2)
place(s, bell(G5, 1.0, 0.45), 0.0)
place(s, bell(D5, 1.0, 0.45), 0.18)
SOUNDS["dialog-warning"] = finish(s, 0.25)

s = silence(0.9)
place(s, bubble(320, 170, 0.28, 0.6), 0.0)
place(s, bubble(260, 140, 0.24, 0.45), 0.2)
SOUNDS["dialog-error"] = finish(s, 0.2)

SOUNDS["bell"] = finish(np.concatenate([bell(G6, 0.8, 0.5), silence(0.1)]), 0.2)
SOUNDS["dialog-question"] = finish(np.concatenate([bell(E6, 0.7, 0.4), silence(0.1)]), 0.2)

s = silence(1.0)
place(s, bell(C6, 0.9, 0.4), 0.0)
place(s, bell(G6, 0.9, 0.4), 0.12)
SOUNDS["complete"] = finish(s, 0.25)

s = silence(0.6)
place(s, bubble(380, 950, 0.16), 0.0)
place(s, bubble(500, 1200, 0.12, 0.35), 0.11)
SOUNDS["device-added"] = finish(s, 0.15)
SOUNDS["power-plug"] = SOUNDS["device-added"]

s = silence(0.6)
place(s, bubble(950, 380, 0.16), 0.0)
place(s, bubble(1200, 500, 0.12, 0.35), 0.11)
SOUNDS["device-removed"] = finish(s, 0.15)
SOUNDS["power-unplug"] = SOUNDS["device-removed"]

s = silence(0.9)
for i in range(7):
    place(s, bubble(rng.uniform(300, 700), rng.uniform(800, 1500), rng.uniform(0.06, 0.12), 0.35), 0.05 * i + rng.uniform(0, 0.03))
SOUNDS["trash-empty"] = finish(s, 0.15)

SOUNDS["audio-volume-change"] = finish(np.concatenate([drop(1700, 1000, 0.08, 0.5), silence(0.05)]), 0)
SOUNDS["window-attention"] = SOUNDS["bell"]


def write_ogg(name, data):
    with tempfile.NamedTemporaryFile(suffix=".wav") as tmp:
        with wave.open(tmp.name, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp.name, "-c:a", "libvorbis", "-q:a", "5",
                        str(OUT / "stereo" / f"{name}.oga")], check=True)


if __name__ == "__main__":
    (OUT / "stereo").mkdir(parents=True, exist_ok=True)
    for name, data in SOUNDS.items():
        write_ogg(name, data)
    (OUT / "index.theme").write_text(
        "[Sound Theme]\nName=Undertow\nComment=Glassy chimes, water drops and bubbles\n"
        "Inherits=ocean,freedesktop\nDirectories=stereo\n\n[stereo]\nOutputProfile=stereo\n")
    print(f"wrote {len(SOUNDS)} sounds to {OUT}")
