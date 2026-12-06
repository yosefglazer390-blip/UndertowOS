#!/usr/bin/env python3
"""Synthesize Coral Keys' sounds: a piano and a "glass" bell, C2..C6 (49 notes each).

Writes config/includes.chroot/usr/share/veil/keys/<voice>/<midi>.wav
(22.05 kHz mono 16-bit WAV, what QtMultimedia's SoundEffect plays instantly).
Each note rings for up to 6 s; the app fades it out early when a note is released.
    python3 tools/make-keys-sounds.py
"""
import os, wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "config/includes.chroot/usr/share/veil/keys")
rng = np.random.default_rng(7)


def freq(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def lowpass(x, cutoff):
    # gentle one-pole low-pass, run twice
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(2):
        y = np.empty_like(x); acc = 0.0
        for i in range(len(x)):
            acc = (1 - a) * x[i] + a * acc
            y[i] = acc
        x = y
    return x


def piano(m, dur=6.0):
    f0 = freq(m)
    t = np.arange(int(SR * dur)) / SR
    B = 0.00012 * (1 + (m - 36) / 30)            # string stiffness: partials go slightly sharp
    bright = np.clip(1.15 - (m - 36) / 70, 0.45, 1.1)
    out = np.zeros_like(t)
    for detune in (-0.9, 0.0, 0.8):              # three strings, a hair apart
        fs = f0 * 2 ** (detune / 1200)
        for n in range(1, 16):
            fn = fs * n * np.sqrt(1 + B * n * n)
            if fn > SR * 0.45:
                break
            amp = (1 / n ** (1.9 / bright)) * (1.0 if n > 1 else 1.15)   # overtones fall off fast: round, not buzzy
            fast = 3.0 + n * 2.2 + (m - 36) * 0.06      # quick fall after the strike (high overtones fastest)
            slow = 0.18 + n * 0.09 + (m - 36) * 0.012   # long ring, so held notes keep singing
            env = 0.5 * np.exp(-fast * t) + 0.5 * np.exp(-slow * t)
            out += amp * env * np.sin(2 * np.pi * fn * t + rng.uniform(0, 2 * np.pi))
    # felt hammer: a short soft thump
    nlen = int(SR * 0.025)
    noise = rng.normal(0, 1, nlen) * np.exp(-np.linspace(0, 6, nlen))
    out[:nlen] += lowpass(noise, min(2000, f0 * 5)) * 0.25
    att = np.minimum(1, t / 0.004)
    rel = np.minimum(1, (dur - t) / 0.6)
    return soften(out * att * rel, min(5000, f0 * 9))


def soften(x, cutoff):
    """one-pole low-pass (fast, vectorised via scipy when present) to take the edge off"""
    try:
        from scipy.signal import lfilter
        a = np.exp(-2 * np.pi * cutoff / SR)
        return lfilter([1 - a], [1, -a], x)
    except ImportError:
        return lowpass(x, cutoff)


def glass(m, dur=6.0):
    f0 = freq(m)
    t = np.arange(int(SR * dur)) / SR
    out = np.zeros_like(t)
    # bell partials; the clashing upper ones are kept quiet so chords don't grate
    for ratio, amp, decay in ((1.0, 1.0, 1.1), (2.0, 0.30, 1.8), (2.76, 0.18, 3.2), (5.40, 0.06, 5.5), (8.93, 0.025, 8.0)):
        fn = f0 * ratio
        if fn > SR * 0.45:
            continue
        shimmer = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
        out += amp * np.exp(-0.5 * decay * t * (1 + (m - 36) / 60)) * np.sin(2 * np.pi * fn * t * shimmer)
    att = np.minimum(1, t / 0.008)
    rel = np.minimum(1, (dur - t) / 0.6)
    return out * att * rel


def save(path, x):
    x = x / max(1e-9, np.max(np.abs(x))) * 0.45        # every note equally loud, with headroom so chords don't clip…
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)


if __name__ == "__main__":
    for voice, fn in (("piano", piano), ("glass", glass)):
        d = os.path.join(OUT, voice)
        os.makedirs(d, exist_ok=True)
        for m in range(36, 85):                          # C2 .. C6
            x = fn(m)
            x *= 1.0 - (m - 36) / 160                    # …then highs a touch softer, like a real piano
            save(os.path.join(d, f"{m}.wav"), x)
        print(voice, "done")
