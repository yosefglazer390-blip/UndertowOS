#!/bin/sh
# Undertow: one-command build.
# Run on Debian 13:   sh build.sh
# It installs the build tools if needed, checks every package name,
# then builds undertow-amd64.hybrid.iso in this folder.
set -e
cd "$(dirname "$0")"

say() { printf '\n\033[1;34m==> %s\033[0m\n' "$1"; }

if ! grep -q 'trixie' /etc/os-release 2>/dev/null; then
  echo "Warning: this doesn't look like Debian 13 (trixie). The build may fail." >&2
fi

if ! sudo -v; then
  echo "This needs admin (sudo) rights. See README: 'not in the sudoers file'." >&2
  exit 1
fi

say "Installing build tools (live-build, make)"
sudo apt-get update -qq
sudo apt-get install -y -qq live-build make

FREE_GB=$(df -Pk . | awk 'NR==2 {print int($4/1024/1024)}')
if [ "$FREE_GB" -lt 9 ]; then
  echo "Only ${FREE_GB} GB free here; the build needs about 10-12 GB." >&2
  echo "Free some space (old build folders are the usual culprit: sudo rm -rf ~/Downloads/<old folder>)," >&2
  echo "or build on a bigger disk. To try anyway: UNDERTOW_FORCE=1 ./build.sh" >&2
  [ -n "${UNDERTOW_FORCE:-}" ] || exit 1
elif [ "$FREE_GB" -lt 12 ]; then
  echo "Note: ${FREE_GB} GB free. That's tight (about 10-12 GB is ideal) but usually enough; carrying on." >&2
fi

say "Checking package names"
sh tools/check-packages.sh
# catch app (QML) mistakes that would only show up as "error loading" inside Undertow
if command -v python3 >/dev/null; then python3 tools/check-qml.py || { echo "Fix the app errors above, then build again."; exit 1; }; fi

# Your own music (assets/user-music): into the Music folder, and one as startup music
SKEL_MUSIC=config/includes.chroot/etc/skel/Music
VEIL_SHARE=config/includes.chroot/usr/share/veil
rm -rf "$SKEL_MUSIC"; rm -f "$VEIL_SHARE"/startup-music.*
found=""
for f in assets/user-music/*; do
  case "$f" in
    *.mp3|*.ogg|*.oga|*.opus|*.flac|*.m4a|*.wav)
      mkdir -p "$SKEL_MUSIC"; cp "$f" "$SKEL_MUSIC/"; [ -n "$found" ] || found="$f" ;;
  esac
done
startup=$(ls assets/user-music/startup.* 2>/dev/null | head -n1 || true)
[ -n "$startup" ] || startup="$found"
if [ -n "$startup" ]; then
  mkdir -p "$VEIL_SHARE"
  cp "$startup" "$VEIL_SHARE/startup-music.${startup##*.}"
  say "Adding your music ($(ls "$SKEL_MUSIC" | wc -l) file(s)); startup music: $(basename "$startup")"
fi

# Your own Flash games (assets/user-flash) go into ~/Games/Flash
SKEL_FLASH=config/includes.chroot/etc/skel/Games/Flash
rm -rf "$SKEL_FLASH"
for f in assets/user-flash/*.swf assets/user-flash/*.SWF; do
  [ -f "$f" ] || continue
  mkdir -p "$SKEL_FLASH"; cp "$f" "$SKEL_FLASH/"
done
[ -d "$SKEL_FLASH" ] && say "Adding your Flash games ($(ls "$SKEL_FLASH" | wc -l) file(s))"

say "Building the ISO (first run takes 15–40 minutes)"
chmod +x auto/* config/hooks/normal/*.hook.* config/includes.chroot/usr/lib/veil/* config/includes.chroot/usr/bin/*
sudo lb clean
lb config
if sudo lb build 2>&1 | tee build.log; then :; fi

if [ -f undertow-amd64.hybrid.iso ]; then
  say "Done: $(pwd)/undertow-amd64.hybrid.iso ($(du -h undertow-amd64.hybrid.iso | cut -f1))"
  echo "Write it to a USB stick with balenaEtcher or Rufus, or boot it in a VM."
else
  say "Build failed. Send the end of build.log:"
  echo "    tail -40 build.log"
  exit 1
fi
