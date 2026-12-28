#!/usr/bin/env python3
"""Draws glass icon tiles in the style of Undertow's newer icons: a dark glass rounded square
with a cyan-to-violet glowing rim, a glossy reflection, light spots and glints, and a glowing
glass motif in the middle.

  make-glass-icons.py [NAME ...]     NAME = vim | vault | unsafe | kate | kvantum | lynis | spectacle   (default: all)

Writes /tmp/glass-icons/NAME.png (full size, see-through background). To use one, copy it to
assets/icons/source/<source>.png and run tools/make-assets.py.
(Undertow Guard and the Metadata Scrubber were drawn the same way: make-guard-icon.py,
make-scrubber-icon.py.)"""
import io, os, subprocess, sys
from PIL import Image, ImageFilter
import numpy as np

S = 1024
X0, Y0, X1, Y1, R = 180, 180, 844, 844, 118
OUT = "/tmp/glass-icons"

# colours run across the whole tile (not each shape's own box, which a straight line doesn't have)
NEON = '''<linearGradient id="neon" gradientUnits="userSpaceOnUse" x1="300" y1="280" x2="740" y2="740">
  <stop offset="0" stop-color="#7fe6ff"/><stop offset="0.55" stop-color="#8f9dff"/><stop offset="1" stop-color="#c77dff"/></linearGradient>'''
GFILL = '''<linearGradient id="gfill" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6fd8ff" stop-opacity="0.36"/>
  <stop offset="0.6" stop-color="#7f8cff" stop-opacity="0.25"/><stop offset="1" stop-color="#b85cff" stop-opacity="0.33"/></linearGradient>'''
AMBER = '''<linearGradient id="amber" gradientUnits="userSpaceOnUse" x1="0" y1="500" x2="0" y2="710"><stop offset="0" stop-color="#ffe08a"/><stop offset="1" stop-color="#ff9a3c"/></linearGradient>'''


def svg(body, defs=""):
    doc = f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-w", str(S), "-h", str(S)], input=doc.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def fade(im, k):
    a = np.asarray(im).astype(np.float32)
    a[..., 3] = np.clip(a[..., 3] * k, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def tile(glass_body, neon_body, core_body, extra_defs=""):
    """Put a motif (three SVG layers: glass fills, neon lines, bright cores) on the glass tile."""
    rim_grad = '''<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#5fd0ff"/><stop offset="0.45" stop-color="#6a8dff"/><stop offset="1" stop-color="#b05cff"/></linearGradient>'''
    body = svg(f'''
      <rect x="{X0}" y="{Y0}" width="{X1-X0}" height="{Y1-Y0}" rx="{R}" fill="url(#bg)"/>
      <rect x="{X0+22}" y="{Y0+22}" width="{X1-X0-44}" height="{Y1-Y0-44}" rx="{R-20}" fill="none" stroke="#ffffff" stroke-opacity="0.16" stroke-width="3"/>
      <path d="M{X0+22} {Y0+R} Q{X0+22} {Y0+22} {X0+R} {Y0+22} H{X1-R} Q{X1-22} {Y0+22} {X1-22} {Y0+R} V470 Q512 500 {X0+22} 470 Z" fill="url(#top)"/>
      <path d="M640 {Y0+24} L{X1-30} {Y0+24} L{X1-30} 300 Z" fill="#ffffff" fill-opacity="0.07"/>''',
      '''<linearGradient id="bg" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#434952"/><stop offset="0.55" stop-color="#20242b"/><stop offset="1" stop-color="#1a1424"/></linearGradient>
      <linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.20"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.08"/></linearGradient>''')
    rim = svg(f'<rect x="{X0+4}" y="{Y0+4}" width="{X1-X0-8}" height="{Y1-Y0-8}" rx="{R-2}" fill="none" stroke="url(#rim)" stroke-width="11"/>', rim_grad)
    rim_core = svg(f'<rect x="{X0+4}" y="{Y0+4}" width="{X1-X0-8}" height="{Y1-Y0-8}" rx="{R-2}" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="2.5"/>')
    blooms = svg('''<ellipse cx="512" cy="184" rx="70" ry="6" fill="#bff3ff"/><ellipse cx="184" cy="500" rx="6" ry="60" fill="#9fe6ff"/>
      <ellipse cx="840" cy="540" rx="6" ry="60" fill="#e0b8ff"/><ellipse cx="560" cy="840" rx="70" ry="6" fill="#e6c4ff"/>''')
    glints = svg('''<g fill="#ffffff"><path d="M268 228 l4 16 16 4 -16 4 -4 16 -4 -16 -16 -4 16 -4z" opacity="0.9"/>
      <path d="M800 790 l3 12 12 3 -12 3 -3 12 -3 -12 -12 -3 12 -3z" opacity="0.85"/></g>''')
    defs = NEON + GFILL + AMBER + extra_defs
    glass, neon, core = svg(glass_body, defs), svg(neon_body, defs), svg(core_body, defs)

    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.alpha_composite(fade(rim.filter(ImageFilter.GaussianBlur(40)), 2.6))
    out.alpha_composite(fade(rim.filter(ImageFilter.GaussianBlur(14)), 3.0))
    out.alpha_composite(fade(rim.filter(ImageFilter.GaussianBlur(5)), 1.6))
    out.alpha_composite(body)
    out.alpha_composite(rim); out.alpha_composite(rim_core)
    out.alpha_composite(fade(blooms.filter(ImageFilter.GaussianBlur(14)), 1.8)); out.alpha_composite(fade(blooms.filter(ImageFilter.GaussianBlur(3)), 0.9))
    out.alpha_composite(glass)
    out.alpha_composite(fade(neon.filter(ImageFilter.GaussianBlur(20)), 2.4))
    out.alpha_composite(fade(neon.filter(ImageFilter.GaussianBlur(5)), 1.2))
    out.alpha_composite(neon); out.alpha_composite(core)
    out.alpha_composite(fade(glints.filter(ImageFilter.GaussianBlur(3)), 1.5)); out.alpha_composite(glints)
    m = int((X1 - X0) * 0.09)
    return out.crop((X0 - m, Y0 - m, X1 + m, Y1 + m))


# ---------------------------------------------------------------- the motifs
def vim():
    """A glass code page with a glowing block cursor and :wq (Vim's save-and-quit)."""
    page = "M348 300 H600 L676 376 V700 Q676 720 656 720 H368 Q348 720 348 700 Z"
    fold = "M600 300 V356 Q600 376 620 376 H676"
    glass = f'''<path d="M388 270 H640 L716 346 V670 Q716 690 696 690 H408 Q388 690 388 670 Z" fill="url(#gfill)" fill-opacity="0.5" stroke="#b9a8ff" stroke-opacity="0.35" stroke-width="3"/>
      <path d="{page}" fill="url(#gfill)"/>
      <path d="M348 320 Q348 300 368 300 H600 L640 340 V430 Q500 410 348 440 Z" fill="#ffffff" fill-opacity="0.12"/>'''
    lines = "".join(f'<path d="M392 {y} H{x}" fill="none" stroke="url(#neon)" stroke-opacity="0.55" stroke-width="9" stroke-linecap="round"/>'
                    for y, x in ((410, 560), (448, 610), (486, 520), (524, 590)))
    neon = f'''<path d="{page}" fill="none" stroke="url(#neon)" stroke-width="8" stroke-linejoin="round"/>
      <path d="{fold}" fill="none" stroke="url(#neon)" stroke-width="6" stroke-linejoin="round"/>
      {lines}
      <text x="392" y="660" font-family="DejaVu Sans Mono, monospace" font-weight="bold" font-size="104" fill="url(#neon)">:wq</text>
      <rect x="600" y="582" width="44" height="86" rx="6" fill="url(#neon)"/>'''
    core = '''<text x="392" y="660" font-family="DejaVu Sans Mono, monospace" font-weight="bold" font-size="104" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="2">:wq</text>
      <rect x="608" y="592" width="28" height="66" rx="4" fill="#ffffff" fill-opacity="0.6"/>'''
    return tile(glass, neon, core)


def vault():
    """A glass USB stick with a glowing padlock in front of it."""
    stick = "M300 470 H620 Q650 470 650 500 V610 Q650 640 620 640 H300 Q270 640 270 610 V500 Q270 470 300 470 Z"
    plug = "M650 505 H740 Q752 505 752 517 V593 Q752 605 740 605 H650 Z"
    glass = f'''<g transform="rotate(-18 512 540)">
        <path d="{stick}" fill="url(#gfill)"/>
        <path d="{plug}" fill="url(#gfill)" fill-opacity="0.6"/>
        <path d="M270 500 Q270 470 300 470 H620 Q650 470 650 500 V530 Q460 520 270 540 Z" fill="#ffffff" fill-opacity="0.14"/>
      </g>
      <path d="M430 520 H594 Q614 520 614 540 V672 Q614 692 594 692 H430 Q410 692 410 672 V540 Q410 520 430 520 Z" fill="url(#gfill)"/>
      <path d="M410 540 Q410 520 430 520 H594 Q614 520 614 540 V580 Q512 568 410 590 Z" fill="#ffffff" fill-opacity="0.16"/>'''
    neon = f'''<g transform="rotate(-18 512 540)">
        <path d="{stick}" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="6" stroke-linejoin="round"/>
        <path d="{plug}" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="5" stroke-linejoin="round"/>
        <rect x="680" y="530" width="22" height="20" rx="3" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="4"/>
        <rect x="680" y="562" width="22" height="20" rx="3" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="4"/>
      </g>
      <path d="M452 520 V452 Q452 392 512 392 Q572 392 572 452 V520" fill="none" stroke="url(#neon)" stroke-width="22" stroke-linecap="round"/>
      <path d="M430 520 H594 Q614 520 614 540 V672 Q614 692 594 692 H430 Q410 692 410 672 V540 Q410 520 430 520 Z" fill="none" stroke="url(#neon)" stroke-width="9" stroke-linejoin="round"/>
      <circle cx="512" cy="590" r="20" fill="url(#neon)"/>
      <path d="M512 600 V644" stroke="url(#neon)" stroke-width="14" stroke-linecap="round"/>'''
    core = '''<path d="M452 520 V452 Q452 392 512 392 Q572 392 572 452 V520" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="6" stroke-linecap="round"/>
      <circle cx="512" cy="590" r="8" fill="#ffffff" fill-opacity="0.7"/>'''
    return tile(glass, neon, core)


def unsafe():
    """A glass globe with an amber warning triangle: the browser that skips the protections."""
    gx, gy, gr = 486, 480, 168
    grid = (f'<ellipse cx="{gx}" cy="{gy}" rx="{gr*0.45:.0f}" ry="{gr}" fill="none" stroke="url(#neon)" stroke-width="6"/>'
            f'<path d="M{gx-gr} {gy} H{gx+gr} M{gx} {gy-gr} V{gy+gr}" stroke="url(#neon)" stroke-width="6"/>'
            f'<path d="M{gx-gr*0.88:.0f} {gy-gr*0.48:.0f} Q{gx} {gy-gr*0.62:.0f} {gx+gr*0.88:.0f} {gy-gr*0.48:.0f} M{gx-gr*0.88:.0f} {gy+gr*0.48:.0f} Q{gx} {gy+gr*0.62:.0f} {gx+gr*0.88:.0f} {gy+gr*0.48:.0f}" fill="none" stroke="url(#neon)" stroke-width="5"/>')
    tri = "M620 500 L730 690 Q738 704 722 704 H518 Q502 704 510 690 Z"
    glass = f'''<circle cx="{gx}" cy="{gy}" r="{gr}" fill="url(#gfill)"/>
      <path d="M{gx-gr+10} {gy-20} Q{gx-gr+20} {gy-gr+20} {gx} {gy-gr+6} Q{gx+80} {gy-gr+14} {gx+120} {gy-gr+60} Q{gx} {gy-80} {gx-gr+10} {gy-20} Z" fill="#ffffff" fill-opacity="0.16"/>
      <path d="{tri}" fill="#ffb14a" fill-opacity="0.28"/>'''
    neon = f'''<circle cx="{gx}" cy="{gy}" r="{gr}" fill="none" stroke="url(#neon)" stroke-width="9"/>
      <g opacity="0.6">{grid}</g>
      <path d="{tri}" fill="none" stroke="url(#amber)" stroke-width="12" stroke-linejoin="round"/>
      <path d="M620 566 V636" stroke="url(#amber)" stroke-width="18" stroke-linecap="round"/>
      <circle cx="620" cy="670" r="11" fill="url(#amber)"/>'''
    core = f'''<path d="{tri}" fill="none" stroke="#fff6dc" stroke-opacity="0.7" stroke-width="3.5" stroke-linejoin="round"/>
      <path d="M620 570 V632" stroke="#fff6dc" stroke-opacity="0.8" stroke-width="5" stroke-linecap="round"/>'''
    return tile(glass, neon, core)


def kate():
    """Code Editor (Kate): a glass editor window with tabs, code lines and big glowing braces."""
    win = "M300 330 H724 Q744 330 744 350 V690 Q744 710 724 710 H300 Q280 710 280 690 V350 Q280 330 300 330 Z"
    glass = f'''<path d="{win}" fill="url(#gfill)"/>
      <path d="M280 350 Q280 330 300 330 H724 Q744 330 744 350 V440 Q512 420 280 450 Z" fill="#ffffff" fill-opacity="0.12"/>
      <path d="M300 300 H420 Q432 300 436 312 L444 330 H290 Z" fill="url(#gfill)" fill-opacity="0.8"/>
      <path d="M440 306 H540 Q552 306 556 318 L560 330 H436 Z" fill="url(#gfill)" fill-opacity="0.45"/>'''
    code = "".join(f'<path d="M{x} {y} H{x2}" fill="none" stroke="url(#neon)" stroke-opacity="{o}" stroke-width="9" stroke-linecap="round"/>'
                   for x, y, x2, o in ((420, 420, 560, .6), (450, 462, 610, .5), (450, 504, 540, .5), (480, 546, 600, .45), (450, 588, 580, .5), (420, 630, 520, .6)))
    neon = f'''<path d="{win}" fill="none" stroke="url(#neon)" stroke-width="8" stroke-linejoin="round"/>
      <path d="M280 372 H744" stroke="url(#neon)" stroke-opacity="0.5" stroke-width="4"/>
      {code}
      <path d="M372 404 Q338 404 338 438 V494 Q338 522 314 522 Q338 522 338 550 V606 Q338 640 372 640" fill="none" stroke="url(#neon)" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>
      <path d="M652 404 Q686 404 686 438 V494 Q686 522 710 522 Q686 522 686 550 V606 Q686 640 652 640" fill="none" stroke="url(#neon)" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>'''
    core = '''<path d="M372 404 Q338 404 338 438 V494 Q338 522 314 522 Q338 522 338 550 V606 Q338 640 372 640" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="4.5" stroke-linecap="round"/>
      <path d="M652 404 Q686 404 686 438 V494 Q686 522 710 522 Q686 522 686 550 V606 Q686 640 652 640" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="4.5" stroke-linecap="round"/>'''
    return tile(glass, neon, core)


def kvantum():
    """Kvantum (the theme engine): a fan of glass colour-swatch cards."""
    card = "M462 300 H562 Q582 300 582 320 V700 Q582 720 562 720 H462 Q442 720 442 700 V320 Q442 300 462 300 Z"
    hues = [("#5fd0ff", -34), ("#8f9dff", -12), ("#c77dff", 12), ("#ff8fd0", 34)]
    glass = "".join(f'''<g transform="rotate({a} 512 690)"><path d="{card}" fill="url(#gfill)"/>
        <path d="M442 320 Q442 300 462 300 H562 Q582 300 582 320 V400 Q512 392 442 410 Z" fill="#ffffff" fill-opacity="0.13"/>
        <circle cx="512" cy="390" r="40" fill="{c}" fill-opacity="0.45"/></g>''' for c, a in hues)
    neon = "".join(f'''<g transform="rotate({a} 512 690)"><path d="{card}" fill="none" stroke="url(#neon)" stroke-width="7" stroke-linejoin="round"/>
        <circle cx="512" cy="390" r="40" fill="none" stroke="{c}" stroke-width="10"/>
        <path d="M478 480 H546 M478 520 H530" stroke="url(#neon)" stroke-opacity="0.55" stroke-width="8" stroke-linecap="round"/></g>''' for c, a in hues)
    neon += '<circle cx="512" cy="690" r="16" fill="url(#neon)"/>'
    core = "".join(f'<g transform="rotate({a} 512 690)"><circle cx="512" cy="390" r="40" fill="none" stroke="#ffffff" stroke-opacity="0.5" stroke-width="3"/></g>' for c, a in hues)
    return tile(glass, neon, core)


def lynis():
    """Lynis (security audit): a glass checklist with ticks and a magnifying glass over it."""
    board = "M346 300 H618 Q638 300 638 320 V700 Q638 720 618 720 H346 Q326 720 326 700 V320 Q326 300 346 300 Z"
    glass = f'''<path d="{board}" fill="url(#gfill)"/>
      <path d="M326 320 Q326 300 346 300 H618 Q638 300 638 320 V410 Q482 392 326 420 Z" fill="#ffffff" fill-opacity="0.12"/>
      <rect x="420" y="276" width="124" height="52" rx="16" fill="url(#gfill)"/>
      <circle cx="618" cy="590" r="92" fill="#ffffff" fill-opacity="0.10"/>'''
    rows = ""
    for i, y in enumerate((400, 470, 540, 610)):
        rows += f'<path d="M372 {y} l18 18 32 -36" fill="none" stroke="url(#neon)" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/>'
        rows += f'<path d="M446 {y+2} H{560 if i % 2 else 590}" stroke="url(#neon)" stroke-opacity="0.55" stroke-width="9" stroke-linecap="round"/>'
    neon = f'''<path d="{board}" fill="none" stroke="url(#neon)" stroke-width="8" stroke-linejoin="round"/>
      <rect x="420" y="276" width="124" height="52" rx="16" fill="none" stroke="url(#neon)" stroke-width="7"/>
      {rows}
      <circle cx="618" cy="590" r="92" fill="none" stroke="url(#neon)" stroke-width="16"/>
      <path d="M684 656 L748 720" stroke="url(#neon)" stroke-width="26" stroke-linecap="round"/>'''
    core = '''<circle cx="618" cy="590" r="92" fill="none" stroke="#ffffff" stroke-opacity="0.5" stroke-width="4"/>
      <path d="M590 528 Q618 512 650 524" fill="none" stroke="#ffffff" stroke-opacity="0.7" stroke-width="7" stroke-linecap="round"/>'''
    return tile(glass, neon, core)


def spectacle():
    """Screenshot (Spectacle): glowing crop corners around a glass camera shutter."""
    glass = '''<circle cx="512" cy="512" r="132" fill="url(#gfill)"/>
      <path d="M392 470 Q420 390 512 380 Q600 384 630 450 Q512 420 392 470 Z" fill="#ffffff" fill-opacity="0.14"/>'''
    blades = ""
    for k in range(6):
        blades += f'<g transform="rotate({k * 60} 512 512)"><path d="M512 380 L590 470 L512 512 Z" fill="none" stroke="url(#neon)" stroke-opacity="0.6" stroke-width="5" stroke-linejoin="round"/></g>'
    c = 'fill="none" stroke="url(#neon)" stroke-width="18" stroke-linecap="round" stroke-linejoin="round"'
    neon = f'''<circle cx="512" cy="512" r="132" fill="none" stroke="url(#neon)" stroke-width="10"/>
      {blades}
      <circle cx="512" cy="512" r="40" fill="none" stroke="url(#neon)" stroke-width="8"/>
      <path d="M312 392 V320 H384" {c}/><path d="M640 320 H712 V392" {c}/>
      <path d="M712 632 V704 H640" {c}/><path d="M384 704 H312 V632" {c}/>'''
    core = '''<circle cx="512" cy="512" r="40" fill="none" stroke="#ffffff" stroke-opacity="0.6" stroke-width="3"/>
      <path d="M312 392 V320 H384 M640 320 H712 V392 M712 632 V704 H640 M384 704 H312 V632" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="5" stroke-linecap="round"/>'''
    return tile(glass, neon, core)


def notes():
    """Tide Notes: a glass notepad with spiral rings, written lines, a wave across it and a small padlock."""
    pad = "M330 320 H640 Q660 320 660 340 V700 Q660 720 640 720 H330 Q310 720 310 700 V340 Q310 320 330 320 Z"
    wave = "M342 560 Q384 520 426 560 T510 560 T594 560"
    lock = "M612 624 H700 Q712 624 712 636 V704 Q712 716 700 716 H612 Q600 716 600 704 V636 Q600 624 612 624 Z"
    rings = "".join(f'<path d="M{x} 340 V290 Q{x} 270 {x+20} 270 Q{x+40} 270 {x+40} 290 V316" fill="none" stroke="url(#neon)" stroke-width="10" stroke-linecap="round"/>'
                    for x in (360, 445, 530))
    glass = f'''<path d="{pad}" fill="url(#gfill)"/>
      <path d="M310 340 Q310 320 330 320 H640 Q660 320 660 340 V430 Q485 412 310 444 Z" fill="#ffffff" fill-opacity="0.13"/>
      <path d="{wave} L660 560 V700 Q660 720 640 720 H330 Q310 720 310 700 V560 Z" fill="#3fc8ff" fill-opacity="0.18"/>
'''
    lines = "".join(f'<path d="M360 {y} H{x2}" fill="none" stroke="url(#neon)" stroke-opacity="{o}" stroke-width="9" stroke-linecap="round"/>'
                    for y, x2, o in ((400, 600, .6), (446, 560, .5), (492, 610, .5)))
    neon = f'''<path d="{pad}" fill="none" stroke="url(#neon)" stroke-width="8" stroke-linejoin="round"/>
      {rings}{lines}
      <path d="{wave}" fill="none" stroke="url(#neon)" stroke-width="16" stroke-linecap="round"/>
      <path d="M622 624 V600 Q622 570 656 570 Q690 570 690 600 V624" fill="none" stroke="url(#neon)" stroke-width="12" stroke-linecap="round"/>
      <path d="{lock}" fill="#2a2440"/>
      <path d="{lock}" fill="url(#gfill)"/>
      <path d="{lock}" fill="none" stroke="url(#neon)" stroke-width="7"/>
      <circle cx="656" cy="664" r="10" fill="url(#neon)"/>'''
    core = f'''<path d="{wave}" fill="none" stroke="#ffffff" stroke-opacity="0.6" stroke-width="4.5" stroke-linecap="round"/>
      <circle cx="656" cy="664" r="4" fill="#ffffff" fill-opacity="0.7"/>'''
    return tile(glass, neon, core)


def sonar():
    """Sonar (system monitor): a round glass sonar screen with rings, a sweeping beam and glowing blips."""
    import math
    cx, cy, r = 512, 520, 210
    sweep_a = math.radians(-50)
    bx, by = cx + r * math.cos(sweep_a), cy + r * math.sin(sweep_a)
    # the beam: a wedge trailing behind the sweep line
    trail = math.radians(-50 - 55)
    tx, ty = cx + r * math.cos(trail), cy + r * math.sin(trail)
    glass = f'''<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#gfill)"/>
      <path d="M{cx} {cy} L{tx:.1f} {ty:.1f} A{r} {r} 0 0 1 {bx:.1f} {by:.1f} Z" fill="#5cff9a" fill-opacity="0.22"/>
      <path d="M{cx - r} {cy} A{r} {r} 0 0 1 {cx + r} {cy} Q{cx} {cy - 60} {cx - r} {cy} Z" fill="#ffffff" fill-opacity="0.10"/>'''
    rings = "".join(f'<circle cx="{cx}" cy="{cy}" r="{rr}" fill="none" stroke="url(#neon)" stroke-opacity="{o}" stroke-width="5"/>'
                    for rr, o in ((70, .45), (140, .45)))
    cross = (f'<path d="M{cx - r + 14} {cy} H{cx + r - 14} M{cx} {cy - r + 14} V{cy + r - 14}" '
             f'stroke="url(#neon)" stroke-opacity="0.35" stroke-width="4"/>')
    blips = [(cx + 95, cy - 60, 15), (cx - 110, cy + 70, 11), (cx + 40, cy + 120, 9)]
    neon = f'''<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="url(#neon)" stroke-width="10"/>
      {rings}{cross}
      <path d="M{cx} {cy} L{bx:.1f} {by:.1f}" stroke="#5cff9a" stroke-width="12" stroke-linecap="round"/>''' + "".join(
        f'<circle cx="{x}" cy="{y}" r="{br + 10}" fill="#5cff9a" fill-opacity="0.25"/><circle cx="{x}" cy="{y}" r="{br}" fill="#5cff9a"/>'
        for x, y, br in blips)
    core = (f'<path d="M{cx} {cy} L{bx:.1f} {by:.1f}" stroke="#ffffff" stroke-opacity="0.7" stroke-width="4" stroke-linecap="round"/>'
            + "".join(f'<circle cx="{x}" cy="{y}" r="{br * 0.45:.1f}" fill="#ffffff" fill-opacity="0.85"/>' for x, y, br in blips)
            + f'<circle cx="{cx}" cy="{cy}" r="12" fill="#ffffff" fill-opacity="0.8"/>')
    return tile(glass, neon, core)


def mail():
    """Proton Mail (Undertow's window): a glass envelope with a glowing padlock on its flap.
    (Undertow's own drawing; Proton's logo is theirs.)"""
    env = "M290 370 H734 Q754 370 754 390 V650 Q754 670 734 670 H290 Q270 670 270 650 V390 Q270 370 290 370 Z"
    flap = "M276 382 L512 548 L748 382"
    lock = "M462 452 H562 Q574 452 574 464 V530 Q574 542 562 542 H462 Q450 542 450 530 V464 Q450 452 462 452 Z"
    glass = f'''<path d="{env}" fill="url(#gfill)"/>
      <path d="M270 390 Q270 370 290 370 H734 Q754 370 754 390 V470 Q512 450 270 480 Z" fill="#ffffff" fill-opacity="0.12"/>
      <path d="M276 382 L512 548 L748 382 Z" fill="#b48cff" fill-opacity="0.16"/>'''
    neon = f'''<path d="{env}" fill="none" stroke="url(#neon)" stroke-width="9" stroke-linejoin="round"/>
      <path d="{flap}" fill="none" stroke="url(#neon)" stroke-width="9" stroke-linejoin="round" stroke-linecap="round"/>
      <path d="M276 662 L452 528 M748 662 L572 528" fill="none" stroke="url(#neon)" stroke-opacity="0.45" stroke-width="6" stroke-linecap="round"/>
      <path d="M478 452 V428 Q478 396 512 396 Q546 396 546 428 V452" fill="none" stroke="url(#neon)" stroke-width="11" stroke-linecap="round"/>
      <path d="{lock}" fill="#2a2440"/>
      <path d="{lock}" fill="url(#gfill)"/>
      <path d="{lock}" fill="none" stroke="url(#neon)" stroke-width="7"/>
      <circle cx="512" cy="492" r="10" fill="url(#neon)"/>
      <path d="M512 500 V520" stroke="url(#neon)" stroke-width="7" stroke-linecap="round"/>'''
    core = '''<path d="M276 382 L450 506" stroke="#ffffff" stroke-opacity="0.5" stroke-width="3.5" stroke-linecap="round"/>
      <path d="M748 382 L574 506" stroke="#ffffff" stroke-opacity="0.5" stroke-width="3.5" stroke-linecap="round"/>
      <circle cx="512" cy="492" r="4" fill="#ffffff" fill-opacity="0.8"/>'''
    return tile(glass, neon, core)


def riptide():
    """Riptide Player: a glass play button riding a curling wave."""
    play = "M420 318 Q420 290 446 304 L668 430 Q692 444 668 458 L446 584 Q420 598 420 570 Z"
    wave = ("M268 640 C320 576 392 560 452 590 C500 614 528 660 584 664 C640 668 680 630 700 596 "
            "C720 630 716 690 668 716 C620 742 548 726 500 700 C440 668 380 672 330 700 C300 716 280 700 268 640 Z")
    curl = "M700 596 C676 560 634 556 612 580 C596 598 606 624 630 624 C648 624 656 606 646 596"
    glass = f'''<path d="{play}" fill="url(#gfill)"/>
      <path d="M420 318 Q420 290 446 304 L620 402 Q520 400 420 440 Z" fill="#ffffff" fill-opacity="0.16"/>
      <path d="{wave}" fill="#3fc8ff" fill-opacity="0.28"/>'''
    neon = f'''<path d="{play}" fill="none" stroke="url(#neon)" stroke-width="10" stroke-linejoin="round"/>
      <path d="M268 640 C320 576 392 560 452 590 C500 614 528 660 584 664 C640 668 680 630 700 596" fill="none" stroke="url(#neon)" stroke-width="14" stroke-linecap="round"/>
      <path d="{curl}" fill="none" stroke="url(#neon)" stroke-width="12" stroke-linecap="round"/>
      <path d="M300 712 C360 676 420 680 480 708 C540 736 610 742 660 720" fill="none" stroke="url(#neon)" stroke-opacity="0.5" stroke-width="8" stroke-linecap="round"/>'''
    core = '''<path d="M268 640 C320 576 392 560 452 590 C500 614 528 660 584 664 C640 668 680 630 700 596" fill="none" stroke="#ffffff" stroke-opacity="0.6" stroke-width="4.5" stroke-linecap="round"/>
      <path d="M446 320 L640 430" stroke="#ffffff" stroke-opacity="0.45" stroke-width="4" stroke-linecap="round"/>'''
    return tile(glass, neon, core)


MOTIFS = {"vim": vim, "vault": vault, "unsafe": unsafe, "kate": kate, "kvantum": kvantum, "lynis": lynis, "spectacle": spectacle, "notes": notes, "sonar": sonar, "mail": mail, "riptide": riptide}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in (sys.argv[1:] or list(MOTIFS)):
        MOTIFS[name]().save(os.path.join(OUT, name + ".png"))
        print("wrote", os.path.join(OUT, name + ".png"))
