#!/usr/bin/env python3
# Draws the Metadata Scrubber icon (a glass photo with a crossed-out location pin breaking into sparkles) in the style of the glass icon tiles.
# Writes /tmp/scrub/scrub.png; tools/make-assets.py takes it from assets/icons/source/guard.png.
import subprocess, io
from PIL import Image, ImageFilter, ImageChops
import numpy as np
S = 1024
def svg(body, defs=""):
    doc = f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-w", str(S), "-h", str(S)], input=doc.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")
def scale_alpha(im, k):
    a = np.asarray(im).astype(np.float32); a[..., 3] = np.clip(a[..., 3] * k, 0, 255); return Image.fromarray(a.astype(np.uint8), "RGBA")

X0, Y0, X1, Y1, R = 180, 180, 844, 844, 118
rim_grad = '''<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#5fd0ff"/><stop offset="0.45" stop-color="#6a8dff"/><stop offset="1" stop-color="#b05cff"/></linearGradient>'''
neon_grad = '''<linearGradient id="neon" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#7fe6ff"/><stop offset="0.55" stop-color="#8f9dff"/><stop offset="1" stop-color="#c77dff"/></linearGradient>'''

# 1. the dark glass body
body = svg(f'''
  <rect x="{X0}" y="{Y0}" width="{X1-X0}" height="{Y1-Y0}" rx="{R}" fill="url(#bg)"/>
  <rect x="{X0+22}" y="{Y0+22}" width="{X1-X0-44}" height="{Y1-Y0-44}" rx="{R-20}" fill="none" stroke="#ffffff" stroke-opacity="0.16" stroke-width="3"/>
  <!-- the glass reflection: lighter top half with a soft horizontal edge, and a diagonal sheen -->
  <path d="M{X0+22} {Y0+R} Q{X0+22} {Y0+22} {X0+R} {Y0+22} H{X1-R} Q{X1-22} {Y0+22} {X1-22} {Y0+R} V470 Q512 500 {X0+22} 470 Z" fill="url(#top)"/>
  <path d="M640 {Y0+24} L{X1-30} {Y0+24} L{X1-30} 300 Z" fill="#ffffff" fill-opacity="0.07"/>
''', f'''<linearGradient id="bg" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#434952"/><stop offset="0.55" stop-color="#20242b"/><stop offset="1" stop-color="#1a1424"/></linearGradient>
<linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.20"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.08"/></linearGradient>''')

# 2. the glowing rim
rim = svg(f'<rect x="{X0+4}" y="{Y0+4}" width="{X1-X0-8}" height="{Y1-Y0-8}" rx="{R-2}" fill="none" stroke="url(#rim)" stroke-width="11"/>', rim_grad)
rim_core = svg(f'<rect x="{X0+4}" y="{Y0+4}" width="{X1-X0-8}" height="{Y1-Y0-8}" rx="{R-2}" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="2.5"/>')

# 3. the motif: a glass photo card with a location pin, crossed out, dissolving into sparkles
card = "M352 330 H612 Q632 330 632 350 V640 Q632 660 612 660 H352 Q332 660 332 640 V350 Q332 330 352 330 Z"
back = "M392 300 H652 Q672 300 672 320 V610 Q672 630 652 630 H392 Q372 630 372 610 V320 Q372 300 392 300 Z"
glass = svg(f'''<g transform="rotate(-6 512 500)">
  <path d="{back}" fill="url(#gfill)" fill-opacity="0.5" stroke="#b9a8ff" stroke-opacity="0.35" stroke-width="3"/>
  <path d="{card}" fill="url(#gfill)"/>
  <!-- a little landscape on the photo -->
  <path d="M352 600 L430 520 L470 556 L540 478 L612 560 V640 Q612 640 612 640 H352 Z" fill="url(#hill)" fill-opacity="1"/>
  <path d="M332 350 Q332 330 352 330 H612 Q632 330 632 350 V430 Q482 410 332 440 Z" fill="#ffffff" fill-opacity="0.12"/>
</g>''', '''<linearGradient id="gfill" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6fd8ff" stop-opacity="0.34"/><stop offset="0.6" stop-color="#7f8cff" stop-opacity="0.24"/><stop offset="1" stop-color="#b85cff" stop-opacity="0.32"/></linearGradient>
<linearGradient id="hill" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4fc0f0" stop-opacity="0.85"/><stop offset="1" stop-color="#9a6cff" stop-opacity="0.85"/></linearGradient>''')
pin = "M482 380 C430 380 404 420 404 456 C404 500 452 548 482 580 C512 548 560 500 560 456 C560 420 534 380 482 380 Z"
neon = svg(f'''<g transform="rotate(-6 512 500)">
  <path d="{card}" fill="none" stroke="url(#neon)" stroke-width="7" stroke-linejoin="round"/>
  <path d="{back}" fill="none" stroke="url(#neon)" stroke-opacity="0.45" stroke-width="3" stroke-linejoin="round"/>
  <path d="{pin}" fill="none" stroke="url(#neon)" stroke-width="12" stroke-linejoin="round"/>
  <circle cx="482" cy="456" r="22" fill="none" stroke="url(#neon)" stroke-width="10"/>
</g>
  <!-- the strike-through -->
  <path d="M380 600 L600 360" fill="none" stroke="url(#neon)" stroke-width="16" stroke-linecap="round"/>
  <!-- the info breaking up into sparkles as it's wiped away -->
  <g fill="url(#neon)">
    <circle cx="644" cy="420" r="12"/><circle cx="680" cy="454" r="8"/><circle cx="662" cy="504" r="9"/>
    <circle cx="700" cy="404" r="4.5"/><circle cx="706" cy="486" r="4"/><circle cx="688" cy="540" r="5"/><circle cx="720" cy="444" r="3"/>
    <path d="M668 344 l9 28 28 9 -28 9 -9 28 -9 -28 -28 -9 28 -9z"/>
    <path d="M716 588 l5 15 15 5 -15 5 -5 15 -5 -15 -15 -5 15 -5z"/>
  </g>
''', neon_grad)
neon_core = svg('<path d="M380 600 L600 360" fill="none" stroke="#ffffff" stroke-opacity="0.8" stroke-width="5" stroke-linecap="round"/>'
                f'<g transform="rotate(-6 512 500)"><path d="{pin}" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="3.5"/></g>')

blooms = svg('''
  <ellipse cx="512" cy="184" rx="70" ry="6" fill="#bff3ff"/>
  <ellipse cx="184" cy="500" rx="6" ry="60" fill="#9fe6ff"/>
  <ellipse cx="840" cy="540" rx="6" ry="60" fill="#e0b8ff"/>
  <ellipse cx="560" cy="840" rx="70" ry="6" fill="#e6c4ff"/>''')
# 4. little star glints on the rim, like the others
glints = svg('''
  <g fill="#ffffff"><path d="M268 228 l4 16 16 4 -16 4 -4 16 -4 -16 -16 -4 16 -4z" opacity="0.9"/>
  <path d="M800 790 l3 12 12 3 -12 3 -3 12 -3 -12 -12 -3 12 -3z" opacity="0.85"/></g>''')

out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
# outer glow from the rim, two sizes
out.alpha_composite(scale_alpha(rim.filter(ImageFilter.GaussianBlur(40)), 2.6))
out.alpha_composite(scale_alpha(rim.filter(ImageFilter.GaussianBlur(14)), 3.0))
out.alpha_composite(scale_alpha(rim.filter(ImageFilter.GaussianBlur(5)), 1.6))
out.alpha_composite(body)
out.alpha_composite(rim); out.alpha_composite(rim_core)
out.alpha_composite(scale_alpha(blooms.filter(ImageFilter.GaussianBlur(14)), 1.8)); out.alpha_composite(scale_alpha(blooms.filter(ImageFilter.GaussianBlur(3)), 0.9))
out.alpha_composite(glass)
out.alpha_composite(scale_alpha(neon.filter(ImageFilter.GaussianBlur(20)), 2.4))
out.alpha_composite(scale_alpha(neon.filter(ImageFilter.GaussianBlur(5)), 1.2))
out.alpha_composite(neon); out.alpha_composite(neon_core)
out.alpha_composite(scale_alpha(glints.filter(ImageFilter.GaussianBlur(3)), 1.5)); out.alpha_composite(glints)
# crop like the other tiles: the tile plus about 9% of room for the glow
m = int((X1 - X0) * 0.09); box = (X0 - m, Y0 - m, X1 + m, Y1 + m)
out = out.crop(box); out.save("/tmp/scrub/scrub.png")
# previews
prev = Image.new("RGBA", (450, 160))
for i, bg in enumerate([(18, 24, 32, 255), (230, 235, 240, 255), (40, 120, 180, 255)]):
    pnl = Image.new("RGBA", (150, 160), bg); pnl.alpha_composite(out.resize((110, 110), Image.LANCZOS), (20, 4)); x = 30
    for s in (32, 22): pnl.alpha_composite(out.resize((s, s), Image.LANCZOS), (x, 122 + (32 - s) // 2)); x += s + 14
    prev.paste(pnl, (i * 150, 0))
prev.save("/tmp/scrub/preview.png")
big = Image.new("RGBA", out.size, (0, 0, 0, 255)); big.alpha_composite(out); big.convert("RGB").resize((420, 420), Image.LANCZOS).save("/tmp/scrub/big.png")
# beside the user's recent tiles, to compare the style
row = Image.new("RGBA", (5 * 200, 200), (10, 12, 16, 255))
for i, f in enumerate(["/home/claude/veil-os/assets/brand/icon-tiles/documents.png", "/home/claude/veil-os/assets/brand/icon-tiles/archives.png", "/home/claude/veil-os/assets/brand/icon-tiles/imageviewer.png", "/home/claude/veil-os/assets/brand/icon-tiles/guard.png", "/tmp/scrub/scrub.png"]):
    row.alpha_composite(Image.open(f).resize((180, 180), Image.LANCZOS), (i * 200 + 10, 10))
row.save("/tmp/scrub/compare.png")
