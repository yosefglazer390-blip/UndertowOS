#!/usr/bin/env python3
"""Build Undertow's binary assets into config/includes.chroot.

  * VeilGraphite icon theme from assets/icons/source/*.png (+ the Ω orb SVG)
  * VeilSlate wallpaper (slate gradient with diagonal blue light streaks)
  * Backgrounds and logos for the splash, SDDM login and Plymouth boot screens
  * Previews for the Plasma global theme

Needs: Python 3 + Pillow, and rsvg-convert (librsvg2-bin) for the orb PNGs.
Run from the repo root:  python3 tools/make-assets.py
"""
import os
import sys
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parent.parent
SHARE = REPO / "config/includes.chroot/usr/share"
SRC_ICONS = REPO / "assets/icons/source"
ORB_SVG = REPO / "assets/brand/veil-orb.svg"
BOOT_SVG = REPO / "assets/brand/undertow-boot.svg"   # the boot splash logo

# Source icon -> freedesktop / KDE icon names it should answer to.
ORB_NAMES = ["veil-orb", "start-here", "start-here-kde", "start-here-kde-plasma", "distributor-logo"]
ICON_NAMES = {
    "start":      ["veil-start"],
    "files":      ["system-file-manager", "org.kde.dolphin"],
    "user":       ["user-identity", "system-users", "preferences-system-users"],
    "documents":  ["folder-documents", "x-office-document"],
    "pictures":   ["folder-pictures"],
    "imageviewer": ["org.kde.gwenview", "image-viewer", "gwenview"],
    "music":      ["multimedia-audio-player", "org.veil.lagoon", "org.kde.elisa", "folder-music"],
    "media":      ["multimedia-video-player", "org.kde.dragonplayer", "folder-videos", "vlc", "mpv"],
    "browser":    ["web-browser", "org.veil.browser", "firefox-esr", "firefox"],
    "email":      ["internet-mail", "mail-client", "thunderbird", "org.kde.kmail2"],
    "prefs":      ["preferences-system", "systemsettings"],
    "network":    ["preferences-system-network", "network-workgroup", "folder-network"],
    "calculator": ["accessories-calculator", "org.kde.kcalc"],
    "trash":      ["user-trash", "user-trash-full"],
    "settings":   ["preferences-desktop", "configure", "preferences-other"],
    "console":    ["utilities-terminal", "org.kde.konsole", "terminal"],
    "texteditor": ["accessories-text-editor", "org.kde.kwrite", "text-editor"],
    "appstore":   ["system-software-install", "plasmadiscover", "org.kde.discover"],
    "calendar":   ["office-calendar", "org.kde.korganizer", "x-office-calendar"],
    "myfiles":    ["veil-my-files"],
    "flash":      ["veil-flash", "rs.ruffle.Ruffle", "ruffle"],
    "chat":       ["org.veil.shoreline", "internet-chat"],
    "torbrowser": ["torbrowser", "org.torproject.torbrowser"],
    "keys":       ["org.veil.keys"],
    "chess":      ["org.veil.chess"],
    "mesocyclone": ["org.veil.mesocyclone", "weather-widget"],
    "paint":      ["org.veil.paint"],
    "tidepool":   ["org.veil.tidepool"],
    "treasurechest": ["org.veil.treasurechest", "keepassxc"],
    "archives":   ["ark", "org.kde.ark"],
    "guard":      ["org.veil.guard"],
    "scrubber":   ["org.veil.scrubber"],
    "vim":        ["gvim", "vim"],
    "vault":      ["org.veil.vault"],
    "unsafebrowser": ["org.veil.unsafe-browser"],
    "kate":       ["kate", "org.kde.kate"],
    "kvantum":    ["kvantum", "kvantummanager"],
    "lynis":      ["lynis", "org.veil.lynis"],
    "spectacle":  ["spectacle", "org.kde.spectacle"],
    "tidenotes":  ["org.veil.tidenotes"],
    "sonar":      ["org.veil.sonar"],
    "protonmail": ["org.veil.protonmail"],
    "riptide":    ["org.veil.riptide"],
    "welcome":    ["org.veil.welcome", "veil-install"],   # Welcome and Install Undertow (the Start orb stays "orb")
    "crashes":    ["tools-report-bug", "org.kde.drkonqi", "drkonqi", "org.kde.drkonqi.coredump.gui"],
    "orb":        ORB_NAMES,      # the glowing Ω ring: Start button, installer, distro logo
}
SIZES = [256, 128, 64, 48, 32, 22]


def rsvg(svg, out, size):
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), str(svg), "-o", str(out)], check=True)


def square(img):
    """Pad a tile to a square transparent canvas."""
    s = max(img.size)
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    canvas.paste(img, ((s - img.width) // 2, (s - img.height) // 2), img)
    return canvas


def link(target, link_path):
    if link_path.exists() or link_path.is_symlink():
        link_path.unlink()
    os.symlink(target, link_path)


def icon_theme():
    root = SHARE / "icons/VeilGraphite"
    if root.exists():
        shutil.rmtree(root)
    dirs = []
    for size in SIZES:
        d = root / f"{size}x{size}/apps"
        d.mkdir(parents=True)
        dirs.append((f"{size}x{size}/apps", size, "Fixed"))
        for src, names in ICON_NAMES.items():
            tile = square(Image.open(SRC_ICONS / f"{src}.png").convert("RGBA"))
            first = d / f"{names[0]}.png"
            if first.is_symlink():          # it used to be another icon's alias: don't write through it
                first.unlink()
            tile.resize((size, size), Image.LANCZOS).save(first)
            for alias in names[1:]:
                link(f"{names[0]}.png", d / f"{alias}.png")

    lines = ["[Icon Theme]", "Name=Undertow Graphite", "Comment=Graphite glass tiles for Undertow",
             "Inherits=breeze-dark,breeze,hicolor", "Example=system-file-manager",
             "Directories=" + ",".join(d for d, _, _ in dirs), ""]
    for d, size, kind in dirs:
        lines += [f"[{d}]", f"Size={size}", "Context=Applications", f"Type={kind}"]
        if kind == "Scalable":
            lines += ["MinSize=16", "MaxSize=512"]
        lines.append("")
    (root / "index.theme").write_text("\n".join(lines))


def wallpaper(w, h):
    """Slate gradient with soft diagonal streaks of blue light."""
    top, bot = (12, 17, 24), (29, 40, 51)
    base = Image.new("RGB", (w, h))
    px = ImageDraw.Draw(base)
    for y in range(h):
        t = y / (h - 1)
        px.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bot)))
    streaks = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(streaks)
    s = w / 1920
    for cx, cy, thick, alpha in [(0.55, 0.62, 120, 70), (0.70, 0.40, 38, 90), (0.40, 0.78, 22, 60), (0.85, 0.22, 60, 40)]:
        x0, y0 = cx * w - 1400 * s, cy * h + 650 * s
        x1, y1 = cx * w + 1400 * s, cy * h - 650 * s
        sd.line([(x0, y0), (x1, y1)], fill=(110, 165, 230, alpha), width=int(thick * s))
    streaks = streaks.filter(ImageFilter.GaussianBlur(28 * s))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([w * 0.45, -h * 0.4, w * 1.3, h * 0.6], fill=(60, 110, 170, 60))
    glow = glow.filter(ImageFilter.GaussianBlur(160 * s))
    out = Image.alpha_composite(base.convert("RGBA"), glow)
    return Image.alpha_composite(out, streaks).convert("RGB")


def assets():
    wp = SHARE / "wallpapers/VeilSlate"
    (wp / "contents/images").mkdir(parents=True, exist_ok=True)
    big = wallpaper(3840, 2160)
    big.save(wp / "contents/images/3840x2160.jpg", quality=92)
    hd = big.resize((1920, 1080), Image.LANCZOS)
    hd.save(wp / "contents/images/1920x1080.jpg", quality=92)
    hd.resize((400, 225), Image.LANCZOS).save(wp / "contents/screenshot.png")
    (wp / "metadata.json").write_text(
        '{\n    "KPlugin": {\n        "Authors": [{ "Name": "Undertow" }],\n'
        '        "Id": "VeilSlate",\n        "License": "CC-BY-SA-4.0",\n        "Name": "Undertow Slate"\n    }\n}\n')

    lnf = SHARE / "plasma/look-and-feel/org.veil.graphite/contents"
    (lnf / "splash/images").mkdir(parents=True, exist_ok=True)
    hd.save(lnf / "splash/images/background.jpg", quality=90)
    shutil.copy(ORB_SVG, lnf / "splash/images/orb.svg")

    sddm = SHARE / "sddm/themes/veil-graphite"
    hd.save(sddm / "background.jpg", quality=90)
    Image.open(SRC_ICONS / "orb.png").convert("RGBA").resize((168, 168), Image.LANCZOS).save(sddm / "orb.png")

    ply = SHARE / "plymouth/themes/veil"
    hd.resize((1280, 720), Image.LANCZOS).save(ply / "background.png")
    # the boot screen and the login screen show the same orb as the Start button
    orb_art = Image.open(SRC_ICONS / "orb.png").convert("RGBA")
    orb_art.resize((200, 200), Image.LANCZOS).save(ply / "orb.png")
    Image.new("RGBA", (8, 6), (44, 52, 62, 230)).save(ply / "track.png")
    Image.new("RGBA", (8, 6), (127, 233, 255, 255)).save(ply / "fill.png")

    # Calamares installer branding (logo, welcome page, slideshow art)
    subprocess.run([sys.executable, str(REPO / "tools/make-installer-art.py")], check=True)

    # Global-theme previews: wallpaper + a mock glossy taskbar with the orb
    (lnf / "previews").mkdir(parents=True, exist_ok=True)
    prev = hd.convert("RGBA")
    d = ImageDraw.Draw(prev)
    for y in range(1080 - 56, 1080):
        t = (y - (1080 - 56)) / 56
        c = (74, 85, 99) if t < 0.48 else (30, 37, 46)
        d.line([(0, y), (1920, y)], fill=c + (235,))
    d.line([(0, 1080 - 56), (1920, 1080 - 56)], fill=(220, 230, 240, 120))
    orb_tmp = REPO / "build-orb.png"
    rsvg(ORB_SVG, orb_tmp, 52)
    orb = Image.open(orb_tmp).convert("RGBA")
    prev.alpha_composite(orb, (10, 1080 - 54))
    for i, src in enumerate(["browser", "files", "music", "console"]):
        tile = square(Image.open(SRC_ICONS / f"{src}.png").convert("RGBA")).resize((44, 44), Image.LANCZOS)
        prev.alpha_composite(tile, (80 + i * 54, 1080 - 50))
    orb_tmp.unlink()
    prev.convert("RGB").save(lnf / "previews/fullscreenpreview.jpg", quality=88)
    prev.convert("RGB").resize((480, 270), Image.LANCZOS).save(lnf / "previews/preview.png")


# Accent colour variants of the VeilGraphite colour scheme (used by Undertow Personalize).
ACCENTS = {
    "Steel":    ((74, 144, 217), (143, 187, 232)),
    "Lagoon":   ((32, 164, 196), (127, 233, 255)),
    "Aurora":   ((34, 170, 116), (92, 255, 176)),
    "Amethyst": ((134, 96, 214), (201, 162, 255)),
    "Ember":    ((214, 116, 48), (255, 179, 107)),
    "Rose":     ((206, 82, 124), (255, 150, 182)),
}


def accent_schemes():
    base = (SHARE / "color-schemes/VeilGraphite.colors").read_text()
    for name, (sel, light) in ACCENTS.items():
        txt = base.replace("74,144,217", ",".join(map(str, sel))).replace("143,187,232", ",".join(map(str, light)))
        dark = tuple(int(c * 0.78) for c in sel)
        txt = txt.replace("58,111,168", ",".join(map(str, dark)))
        txt = txt.replace("ColorScheme=VeilGraphite", f"ColorScheme=VeilGraphite{name}")
        txt = txt.replace("Name=Undertow Graphite", f"Name=Undertow Graphite ({name})")
        (SHARE / f"color-schemes/VeilGraphite{name}.colors").write_text(txt)


if __name__ == "__main__":
    icon_theme()
    assets()
    accent_schemes()
    # Plasma desktop theme reuses the colour scheme for its colours file
    shutil.copy(SHARE / "color-schemes/VeilGraphite.colors", SHARE / "plasma/desktoptheme/veil-graphite/colors")
    print("Assets written under", SHARE)
