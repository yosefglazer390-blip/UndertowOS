#!/usr/bin/env python3
"""Generate Undertow's extra wallpapers (all original, procedurally drawn).

Each becomes a Plasma wallpaper package in usr/share/wallpapers/<Name>/ with
3840x2160 and 1920x1080 JPEGs. Run from the repo root:
    python3 tools/make-wallpapers.py
Needs: Python 3, Pillow, numpy.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "config/includes.chroot/usr/share/wallpapers"
W, H = 3840, 2160
rng = np.random.default_rng(7)


def vgrad(top, bot, w=W, h=H):
    t = np.linspace(0, 1, h)[:, None, None]
    a = np.array(top, float)[None, None, :]
    b = np.array(bot, float)[None, None, :]
    return np.repeat(a + (b - a) * t, w, axis=1)


def to_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def glow(img, color, box, blur, alpha):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(box, fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(img.convert("RGBA"), layer)


def stars(img, n, max_r=3):
    d = ImageDraw.Draw(img)
    for _ in range(n):
        x, y = rng.uniform(0, W), rng.uniform(0, H * 0.6)
        r = rng.uniform(0.6, max_r)
        a = int(rng.uniform(80, 230))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(220, 235, 255, a))
    return img


# --- 1. Aurora Night -------------------------------------------------------
def aurora_night():
    img = to_img(vgrad((6, 10, 22), (12, 24, 34))).convert("RGBA")
    img = stars(img, 900)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    curtain = np.zeros((H, W), np.float32)
    for k, (amp, freq, phase, base, thick, strength) in enumerate(
            [(160, 1.6, 0.0, 0.42, 260, 1.0), (120, 2.3, 1.7, 0.36, 180, 0.7), (90, 3.1, 4.0, 0.48, 120, 0.5)]):
        centre = H * base + amp * np.sin(xx / W * freq * math.pi * 2 + phase)
        dist = (centre - yy)
        band = np.where(dist > 0, np.exp(-dist / (thick * 1.3)), np.exp(dist / (thick * 0.22)))
        streaks = 0.82 + 0.18 * np.sin(xx / 38 + np.sin(xx / 310) * 4 + k)
        curtain += band * streaks * strength
    curtain = np.clip(curtain, 0, 1.4)
    col_low = np.array([60, 255, 170], np.float32)
    col_high = np.array([70, 140, 230], np.float32)
    mix = np.clip((H * 0.5 - yy) / (H * 0.35), 0, 1)[..., None]
    colour = col_low * (1 - mix) + col_high * mix
    layer = to_img(colour * curtain[..., None] * 0.5).filter(ImageFilter.GaussianBlur(10))
    base = np.asarray(img.convert("RGB"), np.float32)
    out = to_img(base + np.asarray(layer, np.float32))
    # dark ridge of hills
    d = ImageDraw.Draw(out)
    pts = [(0, H)] + [(x, H * 0.80 - 90 * math.sin(x / 520) - 50 * math.sin(x / 190 + 1)) for x in range(0, W + 40, 40)] + [(W, H)]
    d.polygon(pts, fill=(6, 9, 14))
    return out


# --- 2. Deep Lagoon ----------------------------------------------------------
def deep_lagoon():
    img = to_img(vgrad((18, 58, 86), (4, 12, 24))).convert("RGBA")
    # god rays from the surface
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(rays)
    for i in range(9):
        x0 = W * (0.15 + i * 0.09) + rng.uniform(-80, 80)
        spread = rng.uniform(140, 320)
        d.polygon([(x0 - 30, 0), (x0 + 30, 0), (x0 + spread + 400, H), (x0 + spread - 200, H)],
                  fill=(150, 210, 240, int(rng.uniform(18, 38))))
    img = Image.alpha_composite(img, rays.filter(ImageFilter.GaussianBlur(40)))
    img = glow(img, (120, 200, 240), (W * 0.25, -H * 0.5, W * 0.85, H * 0.25), 220, 90)
    # bubbles
    bub = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bub)
    for _ in range(70):
        r = float(rng.choice([rng.uniform(8, 30), rng.uniform(30, 90)], p=[0.8, 0.2]))
        x, y = rng.uniform(0, W), rng.uniform(H * 0.15, H)
        bd.ellipse([x - r, y - r, x + r, y + r], outline=(190, 235, 255, 120), width=max(2, int(r / 14)))
        bd.ellipse([x - r * 0.55, y - r * 0.62, x - r * 0.05, y - r * 0.25], fill=(255, 255, 255, 110))
    img = Image.alpha_composite(img, bub.filter(ImageFilter.GaussianBlur(1.2)))
    return img.convert("RGB")


# --- 3. Glass Ribbons --------------------------------------------------------
def glass_ribbons():
    img = to_img(vgrad((14, 18, 26), (30, 38, 50))).convert("RGBA")
    img = glow(img, (60, 110, 170), (W * 0.3, H * 0.1, W * 1.2, H * 1.1), 300, 90)
    for k, (yc, amp, thick, col, a) in enumerate([(0.58, 260, 210, (110, 165, 230), 95), (0.66, 200, 120, (150, 200, 245), 70),
                                                   (0.50, 300, 70, (220, 235, 255), 55)]):
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        top, bot = [], []
        for x in range(-100, W + 101, 20):
            y = H * yc + amp * math.sin(x / W * math.pi * 1.6 + k * 1.3) - x * 0.12
            t = thick * (0.55 + 0.45 * math.sin(x / W * math.pi * 1.1 + k))
            top.append((x, y - t / 2)); bot.append((x, y + t / 2))
        d.polygon(top + bot[::-1], fill=col + (a,))
        # glossy highlight along the upper edge
        d.line(top, fill=(255, 255, 255, 120), width=6)
        img = Image.alpha_composite(img, layer.filter(ImageFilter.GaussianBlur(6)))
    return img.convert("RGB")


# --- 4. Midnight Orbs (bokeh) ------------------------------------------------
def midnight_orbs():
    img = to_img(vgrad((8, 12, 20), (20, 28, 40))).convert("RGBA")
    for blur, count, rmin, rmax, alpha in [(40, 25, 120, 260, 40), (14, 40, 50, 140, 60), (3, 60, 10, 40, 110)]:
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for _ in range(count):
            r = rng.uniform(rmin, rmax)
            # keep orbs mostly along a diagonal sweep
            t = rng.uniform(0, 1)
            x = t * W + rng.normal(0, W * 0.12)
            y = H * (0.85 - 0.6 * t) + rng.normal(0, H * 0.12)
            c = [(74, 144, 217), (143, 187, 232), (92, 200, 220), (180, 160, 230)][int(rng.integers(0, 4))]
            d.ellipse([x - r, y - r, x + r, y + r], fill=c + (int(alpha * rng.uniform(0.5, 1)),))
        img = Image.alpha_composite(img, layer.filter(ImageFilter.GaussianBlur(blur)))
    return img.convert("RGB")


# --- 5. Twilight Waves -------------------------------------------------------
def twilight_waves():
    img = to_img(vgrad((24, 34, 58), (8, 12, 20))).convert("RGBA")
    img = glow(img, (90, 150, 220), (W * 0.2, H * 0.25, W * 0.8, H * 0.6), 260, 110)
    layers = [((38, 52, 72), 0.55, 140, 0.9), ((28, 38, 54), 0.64, 120, 1.4), ((18, 26, 38), 0.73, 100, 2.1), ((11, 16, 24), 0.82, 80, 2.9)]
    for i, (col, yb, amp, freq) in enumerate(layers):
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        edge = [(x, H * yb + amp * math.sin(x / W * math.pi * freq + i * 1.7) + amp * 0.4 * math.sin(x / W * math.pi * freq * 3.1))
                for x in range(0, W + 20, 20)]
        d.polygon([(0, H)] + edge + [(W, H)], fill=col + (255,))
        d.line(edge, fill=(150, 195, 240, 150 - i * 25), width=5)
        img = Image.alpha_composite(img, layer.filter(ImageFilter.GaussianBlur(2)))
    return img.convert("RGB")


# --- 6. Graphite Horizon -----------------------------------------------------
def graphite_horizon():
    img = to_img(vgrad((10, 14, 20), (22, 30, 40))).convert("RGBA")
    horizon = H * 0.58
    img = glow(img, (80, 150, 230), (-W * 0.1, horizon - 140, W * 1.1, horizon + 140), 90, 150)
    grid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(grid)
    cx = W / 2
    for i in range(-30, 31):  # lines converging to the vanishing point
        d.line([(cx, horizon), (cx + i * 260, H)], fill=(110, 170, 235, 70), width=3)
    y, step = horizon + 6, 6
    while y < H:  # horizontal lines getting further apart
        d.line([(0, y), (W, y)], fill=(110, 170, 235, 60), width=2)
        step *= 1.22
        y += step
    img = Image.alpha_composite(img, grid.filter(ImageFilter.GaussianBlur(1.5)))
    d = ImageDraw.Draw(img)
    d.line([(0, horizon), (W, horizon)], fill=(200, 225, 255, 200), width=4)
    return img.convert("RGB")


WALLPAPERS = {
    "VeilAuroraNight": ("Aurora Night", aurora_night),
    "VeilDeepLagoon": ("Deep Lagoon", deep_lagoon),
    "VeilGlassRibbons": ("Glass Ribbons", glass_ribbons),
    "VeilMidnightOrbs": ("Midnight Orbs", midnight_orbs),
    "VeilTwilightWaves": ("Twilight Waves", twilight_waves),
    "VeilGraphiteHorizon": ("Graphite Horizon", graphite_horizon),
}


def save(pkg, name, img):
    d = OUT / pkg
    (d / "contents/images").mkdir(parents=True, exist_ok=True)
    img.save(d / "contents/images/3840x2160.jpg", quality=90)
    small = img.resize((1920, 1080), Image.LANCZOS)
    small.save(d / "contents/images/1920x1080.jpg", quality=90)
    small.resize((400, 225), Image.LANCZOS).save(d / "contents/screenshot.png")
    meta = {"KPlugin": {"Authors": [{"Name": "Undertow"}], "Id": pkg, "License": "CC-BY-SA-4.0", "Name": name}}
    (d / "metadata.json").write_text(json.dumps(meta, indent=4) + "\n")


if __name__ == "__main__":
    for pkg, (name, fn) in WALLPAPERS.items():
        save(pkg, name, fn())
        print("wrote", pkg)
