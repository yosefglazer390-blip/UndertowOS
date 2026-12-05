#!/usr/bin/env python3
"""Generate Undertow's theme SVGs (Graphite and Abyss): Plasma panel background,
Aurorae window decoration and title-bar buttons.

Run from the repo root:  python3 tools/gen-theme-svgs.py
Edit the colours below and rerun to restyle.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "config/includes.chroot/usr/share"
PANEL = ROOT / "plasma/desktoptheme/veil-graphite/widgets/panel-background.svg"
AUR = ROOT / "aurorae/themes/VeilGraphite"

# --- palette -------------------------------------------------------------
GLASS_TOP, GLASS_BOT = "#4a5563", "#1e252e"      # panel / titlebar body
INACT_TOP, INACT_BOT = "#343d48", "#1a2028"
EDGE_LIGHT = "#dce6f0"             # 1px glass highlight
EDGE_DARK = "#0c1118"
BTN_LIGHT, BTN_MID, BTN_DARK = "#c9d2dc", "#6b7684", "#3a4450"
CLOSE_HOT = "#ff6b5a"


def svg(w, h, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
            f'viewBox="0 0 {w} {h}">\n<defs>\n{defs}\n</defs>\n{body}\n</svg>\n')


def vgrad(gid, top, bot, y1, y2, alpha=1.0):
    return (f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" x1="0" y1="{y1}" x2="0" y2="{y2}">'
            f'<stop offset="0" stop-color="{top}" stop-opacity="{alpha}"/>'
            f'<stop offset="0.48" stop-color="{top}" stop-opacity="{alpha * 0.92}"/>'
            f'<stop offset="0.52" stop-color="{bot}" stop-opacity="{alpha}"/>'
            f'<stop offset="1" stop-color="{bot}" stop-opacity="{alpha}"/></linearGradient>')


# --- Plasma panel background (9-slice, plain + translucent) ---------------
# Smooth smoked-graphite glass: soft sheen on the upper half, deep slate below,
# 1px light edge along the top (the panel sits at the bottom of the screen).
PANEL_STOPS = [(0.00, "#6a7684", 0.92), (0.10, "#3e4956", 0.90), (0.50, "#2a333e", 0.90),
               (0.52, "#202832", 0.94), (1.00, "#151b22", 0.96)]


def panel():
    c, m = 4, 40          # corner/edge thickness, centre size
    H = c * 2 + m
    defs, body = [], []
    for row, (prefix, alpha) in enumerate([("", 1.0), ("translucent-", 0.82)]):
        oy = row * (H + 8)
        gid = f"pg{row}"
        stops = "".join(f'<stop offset="{o}" stop-color="{col}" stop-opacity="{round(a * alpha, 3)}"/>'
                        for o, col, a in PANEL_STOPS)
        defs.append(f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" x1="0" y1="{oy}" x2="0" y2="{oy + H}">{stops}</linearGradient>')
        x0, x1, x2 = 0, c, c + m
        y0, y1, y2 = oy, oy + c, oy + c + m
        cells = {
            "topleft": (x0, y0, c, c), "top": (x1, y0, m, c), "topright": (x2, y0, c, c),
            "left": (x0, y1, c, m), "center": (x1, y1, m, m), "right": (x2, y1, c, m),
            "bottomleft": (x0, y2, c, c), "bottom": (x1, y2, m, c), "bottomright": (x2, y2, c, c),
        }
        for name, (x, y, w, h) in cells.items():
            body.append(f'<rect id="{prefix}{name}" x="{x}" y="{y}" width="{w}" height="{h}" fill="url(#{gid})"/>')
        for name in ("topleft", "top", "topright"):
            x, y, w, h = cells[name]
            body.append(f'<rect x="{x}" y="{y}" width="{w}" height="1" fill="{EDGE_LIGHT}" fill-opacity="0.55"/>')
        for i, name in enumerate(("hint-top-margin", "hint-bottom-margin", "hint-left-margin", "hint-right-margin")):
            body.append(f'<rect id="{prefix}{name}" x="{60 + i * 4}" y="{oy}" width="2" height="2" fill="none"/>')
    PANEL.parent.mkdir(parents=True, exist_ok=True)
    PANEL.write_text(svg(80, 2 * H + 8, "\n".join(body), "\n".join(defs)))


# --- Aurorae decoration (rounded glass titlebar, 6px Aero borders) --------
def decoration():
    b, t, m = 6, 30, 20   # border, title height (incl. edges), centre
    defs, body = [], []
    for row, (prefix, top, bot) in enumerate([("decoration", GLASS_TOP, GLASS_BOT),
                                              ("decoration-inactive", INACT_TOP, INACT_BOT)]):
        oy = row * 70
        gid = f"dg{row}"
        defs.append(vgrad(gid, top, bot, oy, oy + t, 0.94))
        side = f"s{row}"
        defs.append(f'<linearGradient id="{side}" x1="0" y1="0" x2="0" y2="1">'
                    f'<stop offset="0" stop-color="{bot}" stop-opacity="0.94"/>'
                    f'<stop offset="1" stop-color="{bot}" stop-opacity="0.94"/></linearGradient>')
        X0, X1, X2 = 0, b, b + m
        Y0, Y1, Y2 = oy, oy + t, oy + t + m
        r = 6
        # top corners carry the rounding
        body.append(f'<path id="{prefix}-topleft" d="M{X0},{Y0 + t} V{Y0 + r} A{r},{r} 0 0 1 {X0 + r},{Y0} H{X1} V{Y0 + t} Z" fill="url(#{gid})"/>')
        body.append(f'<rect id="{prefix}-top" x="{X1}" y="{Y0}" width="{m}" height="{t}" fill="url(#{gid})"/>')
        body.append(f'<path id="{prefix}-topright" d="M{X2},{Y0} H{X2 + b - r} A{r},{r} 0 0 1 {X2 + b},{Y0 + r} V{Y0 + t} H{X2} Z" fill="url(#{gid})"/>')
        body.append(f'<rect x="{X0 + r}" y="{Y0}" width="{X2 + b - 2 * r}" height="1" fill="{EDGE_LIGHT}" fill-opacity="0.45"/>')
        body.append(f'<rect id="{prefix}-left" x="{X0}" y="{Y1}" width="{b}" height="{m}" fill="url(#{side})"/>')
        body.append(f'<rect id="{prefix}-center" x="{X1}" y="{Y1}" width="{m}" height="{m}" fill="{bot}" fill-opacity="0.94"/>')
        body.append(f'<rect id="{prefix}-right" x="{X2}" y="{Y1}" width="{b}" height="{m}" fill="url(#{side})"/>')
        for name, x, w in (("bottomleft", X0, b), ("bottom", X1, m), ("bottomright", X2, b)):
            body.append(f'<rect id="{prefix}-{name}" x="{x}" y="{Y2}" width="{w}" height="{b}" fill="url(#{side})"/>')
        body.append(f'<rect x="{X0}" y="{Y2 + b - 1}" width="{X2 + b}" height="1" fill="{EDGE_DARK}"/>')
    AUR.mkdir(parents=True, exist_ok=True)
    (AUR / "decoration.svg").write_text(svg(40, 140, "\n".join(body), "\n".join(defs)))


# --- Aurorae buttons: plain round gray glass, glyph appears on hover ------
GLYPH = {
    "close": "M5.5,5.5 L12.5,12.5 M12.5,5.5 L5.5,12.5",
    "maximize": "M5.5,5.5 H12.5 V12.5 H5.5 Z",
    "restore": "M5,7 H11 V13 H5 Z M7,7 V5 H13 V11 H11",
    "minimize": "M5.5,12 H12.5",
}


def buttons():
    s = 18
    for name, glyph in GLYPH.items():
        hot_mid = CLOSE_HOT if name == "close" else HOVER_MID
        hot_dark = "#9a2a1f" if name == "close" else HOVER_DARK
        defs = [
            f'<radialGradient id="g" cx="0.5" cy="0.3" r="0.7"><stop offset="0" stop-color="{BTN_LIGHT}"/>'
            f'<stop offset="0.6" stop-color="{BTN_MID}"/><stop offset="1" stop-color="{BTN_DARK}"/></radialGradient>',
            f'<radialGradient id="h" cx="0.5" cy="0.3" r="0.7"><stop offset="0" stop-color="#ffffff"/>'
            f'<stop offset="0.6" stop-color="{hot_mid}"/><stop offset="1" stop-color="{hot_dark}"/></radialGradient>',
            f'<radialGradient id="i" cx="0.5" cy="0.3" r="0.7"><stop offset="0" stop-color="{INACT_LIGHT}"/>'
            f'<stop offset="1" stop-color="{INACT_DARK}"/></radialGradient>',
        ]
        body = []
        states = [("active", "g", False, 1), ("hover", "h", True, 1), ("pressed", "h", True, 0.75),
                  ("inactive", "i", False, 1), ("deactivated", "i", False, 0.45)]
        for i, (state, fill, show, op) in enumerate(states):
            x = i * (s + 2)
            body.append(f'<g id="{state}-center" opacity="{op}" transform="translate({x},0)">'
                        f'<rect width="{s}" height="{s}" fill="none"/>'
                        f'<circle cx="9" cy="9" r="7.5" fill="url(#{fill})" stroke="{EDGE_LIGHT}" stroke-opacity="0.55" stroke-width="1"/>'
                        f'<ellipse cx="9" cy="5.6" rx="4.6" ry="2.4" fill="#ffffff" fill-opacity="0.35"/>'
                        + (f'<path d="{glyph}" stroke="#0e141b" stroke-width="1.6" stroke-linecap="round" fill="none"/>' if show else "")
                        + '</g>')
        (AUR / f"{name}.svg").write_text(svg(5 * (s + 2), s, "\n".join(body), "\n".join(defs)))


# --- the two looks -------------------------------------------------------
THEMES = {
    # Graphite: smoked graphite glass, steel-blue light
    "graphite": dict(PANEL=ROOT / "plasma/desktoptheme/veil-graphite/widgets/panel-background.svg",
                     AUR=ROOT / "aurorae/themes/VeilGraphite",
                     GLASS_TOP="#4a5563", GLASS_BOT="#1e252e", INACT_TOP="#343d48", INACT_BOT="#1a2028",
                     EDGE_LIGHT="#dce6f0", EDGE_DARK="#0c1118",
                     BTN_LIGHT="#c9d2dc", BTN_MID="#6b7684", BTN_DARK="#3a4450",
                     INACT_LIGHT="#7b8592", INACT_DARK="#2c343e",
                     HOVER_MID="#8fbbe8", HOVER_DARK="#3d6fa3", CLOSE_HOT="#ff6b5a",
                     PANEL_STOPS=[(0.00, "#6a7684", 0.92), (0.10, "#3e4956", 0.90), (0.50, "#2a333e", 0.90),
                                  (0.52, "#202832", 0.94), (1.00, "#151b22", 0.96)]),
    # Abyss: true black glass, a glossy Aero sheen and a cyan rim of light
    "abyss": dict(PANEL=ROOT / "plasma/desktoptheme/veil-abyss/widgets/panel-background.svg",
                  AUR=ROOT / "aurorae/themes/VeilAbyss",
                  GLASS_TOP="#1d232c", GLASS_BOT="#030405", INACT_TOP="#111419", INACT_BOT="#020203",
                  EDGE_LIGHT="#7fe9ff", EDGE_DARK="#000000",
                  BTN_LIGHT="#6c7684", BTN_MID="#1e242c", BTN_DARK="#050608",
                  INACT_LIGHT="#3a414b", INACT_DARK="#0a0c0f",
                  HOVER_MID="#7fe9ff", HOVER_DARK="#1f7fa8", CLOSE_HOT="#ff6b5a",
                  PANEL_STOPS=[(0.00, "#2e3641", 0.92), (0.10, "#12161c", 0.92), (0.50, "#07090c", 0.94),
                               (0.52, "#020304", 0.96), (1.00, "#000000", 0.97)]),
}

if __name__ == "__main__":
    import sys
    for theme in (sys.argv[1:] or THEMES):
        globals().update(THEMES[theme])
        panel()
        decoration()
        buttons()
        print(f"{theme}: SVGs written under", ROOT)
