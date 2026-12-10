#!/usr/bin/env python3
"""Put Tide Pool together from assets/arcade/src.
  build-arcade.py qml   → the plasmoid's contents/code/arcade.js (+ sounds)
  build-arcade.py web OUT.html → a single web page with everything inside (for trying it out)"""
import base64, glob, os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "arcade", "src")
ORDER = ["core.js",
         "solitaire.js", "mines.js", "sudoku.js", "shellmatch.js",      # puzzles and cards
         "stack.js", "eel.js", "breaker.js", "drift.js",                # arcade
         "four.js", "checkers.js", "pearls.js", "words.js",            # board and word
         "g2048.js", "memory.js", "bubbles.js", "pinball.js"]          # quick and casual
PLASMOID = os.path.join(ROOT, "config", "includes.chroot", "usr", "share", "plasma", "plasmoids", "org.veil.tidepool", "contents")


def files():
    rest = sorted(os.path.basename(p) for p in glob.glob(os.path.join(SRC, "*.js")) if os.path.basename(p) not in ORDER)
    return ORDER + rest


def joined():
    return "\n".join(open(os.path.join(SRC, f), encoding="utf-8").read() for f in files() if os.path.exists(os.path.join(SRC, f)))


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "qml"
    if what == "qml":
        os.makedirs(os.path.join(PLASMOID, "code"), exist_ok=True)
        with open(os.path.join(PLASMOID, "code", "arcade.js"), "w", encoding="utf-8") as f:
            f.write(".pragma library\n// Made by tools/build-arcade.py from assets/arcade/src. Edit those, not this.\n")
            f.write(joined())
            f.write("\nfunction create(host) { return new Arcade(host) }\n")
        snd = os.path.join(PLASMOID, "sounds")
        os.makedirs(snd, exist_ok=True)
        for w in glob.glob(os.path.join(ROOT, "assets", "arcade", "sounds", "*.wav")):
            shutil.copy(w, snd)
        print("built", os.path.join(PLASMOID, "code", "arcade.js"))
    else:
        out = sys.argv[2]
        sounds = {}
        for w in sorted(glob.glob(os.path.join(ROOT, "assets", "arcade", "sounds", "*.wav"))):
            sounds[os.path.basename(w)[:-4]] = base64.b64encode(open(w, "rb").read()).decode()
        import json
        page = open(os.path.join(ROOT, "assets", "arcade", "web.html"), encoding="utf-8").read()
        page = page.replace("/*ARCADE*/", joined()).replace("/*SOUNDS*/", json.dumps(sounds))
        open(out, "w", encoding="utf-8").write(page)
        print("built", out)


main()
