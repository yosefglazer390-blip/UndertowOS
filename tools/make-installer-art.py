#!/usr/bin/env python3
"""Undertow installer (Calamares) artwork, from the brand assets and wallpapers:
   undertow-logo.png (the new Ω-and-waves logo), welcome.png (the welcome page),
   slides/*.jpg (slideshow backgrounds) and icons/*.png (the apps the slideshow shows).
   Run from the project root: python3 tools/make-installer-art.py"""
import base64, os, shutil, subprocess
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "config/includes.chroot/etc/calamares/branding/veil")
WALL = os.path.join(ROOT, "config/includes.chroot/usr/share/wallpapers")
ICONS = os.path.join(ROOT, "config/includes.chroot/usr/share/icons/VeilGraphite/256x256/apps")
TMP = "/tmp/undertow-installer-art"
os.makedirs(TMP, exist_ok=True); os.makedirs(os.path.join(OUT, "slides"), exist_ok=True); os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)

def cover(src, w, h):
    im = Image.open(src).convert("RGB"); r = max(w / im.width, h / im.height)
    im = im.resize((int(im.width * r) + 1, int(im.height * r) + 1), Image.LANCZOS)
    return im.crop(((im.width - w) // 2, (im.height - h) // 2, (im.width - w) // 2 + w, (im.height - h) // 2 + h))
b64 = lambda p: base64.b64encode(open(p, "rb").read()).decode()

# the logo
# the orb (the same art as the Start button), at 512 px
Image.open(os.path.join(ROOT, "assets/icons/source/orb.png")).convert("RGBA").resize((512, 512), Image.LANCZOS).save(f"{TMP}/logo512.png")
Image.open(f"{TMP}/logo512.png").resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "undertow-logo.png"))

# the welcome page: Sunlit Deep, the logo, the wordmark
W, H = 1600, 900
cover(os.path.join(WALL, "VeilSunlitDeep/contents/images/1920x1080.jpg"), W, H).save(f"{TMP}/welcome-bg.jpg", quality=92)
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
  <linearGradient id="shade" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#03101a" stop-opacity=".88"/><stop offset=".55" stop-color="#03101a" stop-opacity=".45"/><stop offset="1" stop-color="#03101a" stop-opacity=".05"/></linearGradient>
  <linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset=".6" stop-color="#03101a" stop-opacity="0"/><stop offset="1" stop-color="#03101a" stop-opacity=".7"/></linearGradient>
  <radialGradient id="halo" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#3fc8ff" stop-opacity=".45"/><stop offset="1" stop-color="#3fc8ff" stop-opacity="0"/></radialGradient>
  <linearGradient id="word" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".55" stop-color="#e2f7ff"/><stop offset="1" stop-color="#8fdcff"/></linearGradient>
  <filter id="glow" x="-20%" y="-40%" width="140%" height="180%"><feGaussianBlur stdDeviation="10" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <filter id="soft"><feDropShadow dx="0" dy="6" stdDeviation="8" flood-color="#000" flood-opacity=".55"/></filter>
</defs>
<image href="data:image/jpeg;base64,{b64(TMP + '/welcome-bg.jpg')}" width="{W}" height="{H}"/>
<rect width="{W}" height="{H}" fill="url(#shade)"/><rect width="{W}" height="{H}" fill="url(#floor)"/>
<circle cx="330" cy="450" r="290" fill="url(#halo)"/>
<image href="data:image/png;base64,{b64(TMP + '/logo512.png')}" x="130" y="250" width="400" height="400" filter="url(#soft)"/>
<text x="610" y="440" font-family="Poppins" font-weight="500" font-size="150" fill="url(#word)" filter="url(#glow)" letter-spacing="2">Undertow</text>
<text x="618" y="520" font-family="Poppins" font-weight="300" font-size="44" fill="#cfefff">Your everyday computer,</text>
<text x="618" y="578" font-family="Poppins" font-weight="300" font-size="44" fill="#cfefff">with privacy underneath.</text>
<rect x="618" y="630" rx="26" ry="26" width="190" height="52" fill="#ffffff" fill-opacity=".14" stroke="#bff0ff" stroke-opacity=".6"/>
<text x="713" y="667" text-anchor="middle" font-family="Poppins" font-weight="500" font-size="30" fill="#ffffff">Installer</text>
</svg>'''
open(f"{TMP}/welcome.svg", "w").write(svg)
subprocess.run(["rsvg-convert", "-w", "800", "-h", "450", f"{TMP}/welcome.svg", "-o", os.path.join(OUT, "welcome.png")], check=True)

# slideshow backgrounds (one per slide, from Undertow's wallpapers)
SLIDES = ["VeilSunlitDeep", "VeilDeepLagoon", "VeilAuroraBubbles", "VeilNeonCurrent", "VeilCircuitTide", "VeilAuroraNight", "VeilMidnightOrbs"]
for i, name in enumerate(SLIDES, 1):
    src = os.path.join(WALL, name, "contents/images/1920x1080.jpg")
    cover(src, 1280, 720).save(os.path.join(OUT, "slides", f"{i}.jpg"), quality=80, optimize=True)

# the app icons the slides show
for n in ["web-browser", "torbrowser", "org.veil.shoreline", "multimedia-audio-player", "org.veil.chess", "org.veil.keys", "org.veil.tidepool", "org.veil.treasurechest",
          "veil-flash", "preferences-desktop", "org.kde.discover", "veil-my-files"]:
    shutil.copy(os.path.join(ICONS, n + ".png"), os.path.join(OUT, "icons", n + ".png"))
Image.open(f"{TMP}/logo512.png").resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "icons", "undertow.png"))
print("installer artwork written to", os.path.relpath(OUT, ROOT))
