#!/usr/bin/env python3
"""Copy the shared screensaver pieces (assets/screensaver) into the two packages that use
them: the screensaver window (plasmoid) and the lock-screen wallpaper. Run after editing
assets/screensaver/scenes.js or SceneView.qml."""
import os, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "screensaver")
SHARE = os.path.join(ROOT, "config", "includes.chroot", "usr", "share", "plasma")
LOGO = os.path.join(ROOT, "config", "includes.chroot", "etc", "calamares", "branding", "veil", "undertow-logo.png")
for pkg in (os.path.join(SHARE, "plasmoids", "org.veil.screensaver"), os.path.join(SHARE, "wallpapers", "org.veil.screensaver")):
    c = os.path.join(pkg, "contents")
    for d in ("code", "ui", "images"):
        os.makedirs(os.path.join(c, d), exist_ok=True)
    with open(os.path.join(c, "code", "scenes.js"), "w", encoding="utf-8") as f:
        f.write(".pragma library\n// Copied by tools/build-screensaver.py from assets/screensaver/scenes.js. Edit that, not this.\n")
        f.write(open(os.path.join(SRC, "scenes.js"), encoding="utf-8").read())
    shutil.copy(os.path.join(SRC, "SceneView.qml"), os.path.join(c, "ui", "SceneView.qml"))
    shutil.copy(LOGO, os.path.join(c, "images", "logo.png"))
    print("updated", os.path.relpath(pkg, ROOT))
