#!/usr/bin/env python3
# Draws the Undertow Guard icon (a glass shield with a neon check) in the style of the glass icon tiles.
# Writes /tmp/guard/guard.png; tools/make-assets.py takes it from assets/icons/source/guard.png.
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

# 3. the shield, made of glass
shield = "M512 268 L706 332 C706 478 680 630 512 742 C344 630 318 478 318 332 Z"
inner = "M512 306 L670 358 C670 482 648 606 512 700 C376 606 354 482 354 358 Z"
back = "M548 296 L728 356 C728 492 704 634 548 738 C392 634 368 492 368 356 Z"
glass = svg(f'''<g transform="translate(512 505) scale(0.86) translate(-512 -505)">
  <path d="{back}" fill="url(#gfill)" fill-opacity="0.55" stroke="#b9a8ff" stroke-opacity="0.35" stroke-width="3"/>
  <path d="{shield}" fill="url(#gfill)"/>
  <path d="M512 268 L706 332 C706 390 702 436 694 470 Q512 436 330 470 C322 436 318 390 318 332 Z" fill="#ffffff" fill-opacity="0.13"/>
  <path d="M340 350 L512 292 L512 320 L370 368 Z" fill="#ffffff" fill-opacity="0.18"/>
</g>''', '''<linearGradient id="gfill" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6fd8ff" stop-opacity="0.38"/><stop offset="0.6" stop-color="#7f8cff" stop-opacity="0.26"/><stop offset="1" stop-color="#b85cff" stop-opacity="0.34"/></linearGradient>''')
neon = svg(f'''<g transform="translate(512 505) scale(0.86) translate(-512 -505)">
  <path d="{shield}" fill="none" stroke="url(#neon)" stroke-width="9" stroke-linejoin="round"/>
  <path d="{inner}" fill="none" stroke="url(#neon)" stroke-opacity="0.55" stroke-width="3.5" stroke-linejoin="round"/>
  <!-- the check mark -->
  <path d="M430 506 L494 568 L604 432" fill="none" stroke="url(#neon)" stroke-width="24" stroke-linecap="round" stroke-linejoin="round"/>
  <!-- circuit traces with little nodes, like the other tiles -->
  <path d="M378 420 H410 L426 404" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="3"/>
  <path d="M646 610 H608 L592 626" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="3"/>
  <path d="M512 640 V672" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="3"/>
  <circle cx="378" cy="420" r="6" fill="none" stroke="url(#neon)" stroke-width="3"/>
  <circle cx="646" cy="610" r="6" fill="none" stroke="url(#neon)" stroke-width="3"/>
  <circle cx="512" cy="680" r="6" fill="none" stroke="url(#neon)" stroke-width="3"/>
</g>''', neon_grad)
neon_core = svg('<g transform="translate(512 505) scale(0.86) translate(-512 -505)"><path d="M430 506 L494 568 L604 432" fill="none" stroke="#ffffff" stroke-opacity="0.8" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>'
                f'<path d="{shield}" fill="none" stroke="#ffffff" stroke-opacity="0.45" stroke-width="2.5" stroke-linejoin="round"/></g>')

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
out = out.crop(box); out.save("/tmp/guard/guard.png")
# previews
prev = Image.new("RGBA", (450, 160))
for i, bg in enumerate([(18, 24, 32, 255), (230, 235, 240, 255), (40, 120, 180, 255)]):
    pnl = Image.new("RGBA", (150, 160), bg); pnl.alpha_composite(out.resize((110, 110), Image.LANCZOS), (20, 4)); x = 30
    for s in (32, 22): pnl.alpha_composite(out.resize((s, s), Image.LANCZOS), (x, 122 + (32 - s) // 2)); x += s + 14
    prev.paste(pnl, (i * 150, 0))
prev.save("/tmp/guard/preview.png")
big = Image.new("RGBA", out.size, (0, 0, 0, 255)); big.alpha_composite(out); big.convert("RGB").resize((420, 420), Image.LANCZOS).save("/tmp/guard/big.png")
# beside the user's recent tiles, to compare the style
row = Image.new("RGBA", (4 * 200, 200), (10, 12, 16, 255))
for i, f in enumerate(["/home/claude/veil-os/assets/brand/icon-tiles/documents.png", "/home/claude/veil-os/assets/brand/icon-tiles/archives.png", "/home/claude/veil-os/assets/brand/icon-tiles/imageviewer.png", "/tmp/guard/guard.png"]):
    row.alpha_composite(Image.open(f).resize((180, 180), Image.LANCZOS), (i * 200 + 10, 10))
row.save("/tmp/guard/compare.png")
