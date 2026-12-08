"""Reef Chess pieces: an original Frutiger Aero gel-glass set with smooth, symmetric, classically proportioned shapes (white = clear sky glass, black = deep ocean glass glowing cyan).
Writes <out>/{w,b}{p,n,b,r,q,k}.svg, 100x100 each."""
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "pieces"
os.makedirs(OUT, exist_ok=True)

# New Reef Chess silhouettes: smooth, symmetric (right half drawn, mirrored), classic proportions, one shared base.
CX = 50
def sym(start, segs):
    """start: (dx, y) on the centre line at the top; segs: right-half segments, each ("C", c1, c2, p) or ("L", p),
    with points as (dx, y) offsets from the centre; the path ends on the centre line at the bottom. Mirrored to a closed shape."""
    P = lambda q, s=1: f"{CX + s * q[0]:.2f} {q[1]:.2f}"
    d = f"M{P(start)}"
    pts = [start]
    for sg in segs:
        if sg[0] == "C": d += f" C{P(sg[1])} {P(sg[2])} {P(sg[3])}"; pts.append(sg[3])
        else: d += f" L{P(sg[1])}"; pts.append(sg[1])
    # back up the left side: reverse each segment, mirrored
    for i in range(len(segs) - 1, -1, -1):
        sg = segs[i]; prev = pts[i]
        if sg[0] == "C": d += f" C{P(sg[2], -1)} {P(sg[1], -1)} {P(prev, -1)}"
        else: d += f" L{P(prev, -1)}"
    return d + " Z"
def circle(cx, cy, r): return f"M{cx - r:.2f} {cy:.2f} A{r} {r} 0 1 0 {cx + r:.2f} {cy:.2f} A{r} {r} 0 1 0 {cx - r:.2f} {cy:.2f} Z"
def ring(y, hw, h=5):   # a rounded collar ring
    return sym((0, y), [("L", (hw - 2, y)), ("C", (hw + 1, y), (hw + 1, y + h), (hw - 2, y + h)), ("L", (0, y + h))])

BASE = sym((0, 82), [("L", (24, 82)), ("C", (28, 82), (29, 84), (29, 86)), ("L", (31, 87.5)), ("C", (33, 88), (33, 93), (30, 93)), ("L", (0, 93))])

def body(top_y, top_hw, waist_y, waist_hw, foot_hw=22, foot_y=82):
    """a turned body: from a narrow top, pinched at the waist, flaring smoothly to the foot"""
    return sym((0, top_y), [("L", (top_hw, top_y)),
        ("C", (top_hw, top_y + (waist_y - top_y) * 0.5), (waist_hw, waist_y - 4), (waist_hw, waist_y)),
        ("C", (waist_hw, waist_y + (foot_y - waist_y) * 0.55), (foot_hw - 2, foot_y - 6), (foot_hw, foot_y)), ("L", (0, foot_y))])

SHAPES = {
  "p": [body(50, 8, 58, 8.5, 20), ring(46, 13, 5), circle(50, 33, 11.5), BASE],
  "r": [
    # tower with three merlons on top
    "M27 20 L37 20 L37 27 L45 27 L45 20 L55 20 L55 27 L63 27 L63 20 L73 20 L73 35 Q73 38 70 38 L30 38 Q27 38 27 35 Z",
    sym((0, 38), [("L", (17, 38)), ("C", (17, 52), (18, 63), (20, 72)), ("L", (0, 72))]),
    ring(72, 22, 5), body(77, 21, 79, 21, 23), BASE],
  "n": [
    # a horse's head facing left: head tilted down to a low, rounded muzzle; a deep notch under the jaw;
    # a long nose and high forehead; ear up and forward; an arched, maned neck
    "M33 77 C31 70 33 62 38 56 C41 52.5 43 50 42 47 C36 49 28 52.5 22 54 C18 55 14 53.5 13.5 50.5 "
    "C13 47.5 14.5 45 17 43 C21 39 26 32 30.5 25 C32.5 22 35 19.5 38 17.5 L41.5 6.5 C44 9.5 46.5 13 47.5 16 "
    "C56 16 63.5 21 68 29.5 C72.5 37.5 73.5 48 73 58 C72.5 66 72 72 71.5 77 Z",
    ring(76, 24, 6), BASE],
  "b": [
    circle(50, 12, 4.5),
    # the mitre: a teardrop
    sym((0, 16.5), [("C", (5, 20), (13, 28), (13, 38)), ("C", (13, 45), (9, 50), (6, 52)), ("L", (0, 52))]),
    ring(51, 14, 5), body(56, 7, 60, 7, 20), BASE],
  "q": [
    # a crown of five points with pearls, over a turned body
    sym((0, 19), [("L", (4.5, 36)), ("L", (10, 17)), ("L", (14, 37)), ("L", (22, 20)), ("C", (19, 30), (16, 37), (14, 42)), ("L", (0, 42))]),
    circle(50, 15, 4.2), circle(40, 13.5, 4), circle(60, 13.5, 4), circle(28, 17, 3.8), circle(72, 17, 3.8),
    ring(41, 16, 5), body(46, 9, 52, 9, 21), BASE],
  "k": [
    # a cross on a small dome, over a flared crown cup and a turned body
    "M47 3 L53 3 L53 8 L58 8 L58 13.5 L53 13.5 L53 20 L47 20 L47 13.5 L42 13.5 L42 8 L47 8 Z",
    sym((0, 19), [("C", (5, 19), (8, 22), (8, 25)), ("L", (0, 25))]),
    sym((0, 24), [("L", (17, 24)), ("C", (17, 31), (13, 36), (12, 42)), ("L", (0, 42))]),
    ring(41, 15, 5), body(46, 9, 52, 9, 22), BASE],
}
DETAIL = {
  "n": ["M33.4 27.6 A1.4 1.4 0 1 1 33.3 27.6 Z",                                  # eye (a solid dot)
        "M16 46.5 C17 44.8 18.8 44.6 19.8 45.8",                                 # nostril
        "M14 51.2 C15.8 51.9 17.5 52 19.2 51.6",                                  # mouth
        "M50 17.5 C57.5 20.5 63 27 66.5 36 M56.5 26 C61.5 31 64 38 65 47 M61.5 39 C63.5 44.5 64.5 50 64.5 57"],   # mane   # mane
  "b": ["M54 28 L45.5 39"],                                        # the mitre's slit
  "r": ["M34 48 L66 48"],
  "q": ["M36 37 L64 37"],
  "k": ["M35 36 L65 36"],
}

STYLE = {
  # white: clear sky glass; black: deep ocean glass with a cyan glow inside
  "w": dict(top="#ffffff", mid="#e2f8ff", low="#a9e1f4", bot="#62bcdf", line="#11628c", glow="#ffffff", glowOp=0.85,
            detail="#3b8db3", spark=1.0, rim="#ffffff", rimOp=0.0, shadow="#0b3a55"),
  "b": dict(top="#3d8fb5", mid="#12506f", low="#08304a", bot="#031521", line="#01111b", glow="#44e3ff", glowOp=0.7,
            detail="#7fe8ff", spark=0.9, rim="#8fefff", rimOp=0.6, shadow="#000000"),
}
for color, st in STYLE.items():
    for kind, paths in SHAPES.items():
        body = "\n".join(f'  <path d="{d}"/>' for d in paths)
        det = "\n".join(f'  <path d="{d}"/>' for d in DETAIL.get(kind, []))
        svg = f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100">
<!-- Reef Chess {"white" if color == "w" else "black"} {kind}: original Frutiger Aero gel-glass artwork for Undertow -->
<defs>
  <linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{st["top"]}"/><stop offset="0.38" stop-color="{st["mid"]}"/>
    <stop offset="0.72" stop-color="{st["low"]}"/><stop offset="1" stop-color="{st["bot"]}"/>
  </linearGradient>
  <radialGradient id="glow" cx="0.5" cy="0.92" r="0.6">
    <stop offset="0" stop-color="{st["glow"]}" stop-opacity="{st["glowOp"]}"/><stop offset="1" stop-color="{st["glow"]}" stop-opacity="0"/>
  </radialGradient>
  <linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffffff" stop-opacity="0.95"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.12"/>
  </linearGradient>
  <clipPath id="c">
{body}
  </clipPath>
  <filter id="s" x="-25%" y="-25%" width="150%" height="150%"><feDropShadow dx="0" dy="3" stdDeviation="2.4" flood-color="{st["shadow"]}" flood-opacity="0.45"/></filter>
</defs>
<g filter="url(#s)" fill="url(#g)" stroke="{st["line"]}" stroke-width="3" stroke-linejoin="round">
{body}
</g>
<g clip-path="url(#c)">
  <rect x="0" y="40" width="100" height="60" fill="url(#glow)"/>
  <ellipse cx="44" cy="14" rx="44" ry="30" fill="url(#gloss)"/>
  <ellipse cx="34" cy="20" rx="6" ry="3.5" fill="#ffffff" opacity="{st["spark"]}" transform="rotate(-25 34 20)"/>
</g>
<g fill="none" stroke="{st["rim"]}" stroke-width="1.1" stroke-linejoin="round" opacity="{st["rimOp"]}">
{body}
</g>
<g fill="none" stroke="{st["detail"]}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
{det}
</g>
</svg>
"""
        open(os.path.join(OUT, f"{color}{kind}.svg"), "w").write(svg)
print("wrote 12 pieces to", OUT)
