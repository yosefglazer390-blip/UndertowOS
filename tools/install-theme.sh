#!/bin/sh
# Try the Undertow Graphite theme on an existing Debian 13 / KDE Plasma 6 machine
# without building an ISO. Installs into your home folder only (no sudo).
#
#   sudo apt install qt-style-kvantum qt-style-kvantum-themes   # once
#   ./tools/install-theme.sh            # install + apply
#   ./tools/install-theme.sh --remove   # undo
set -e

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$REPO/config/includes.chroot/usr/share"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"

if [ "$1" = "--remove" ]; then
  rm -rf "$DATA/icons/VeilGraphite" "$DATA/color-schemes/VeilGraphite.colors" \
         "$DATA/plasma/look-and-feel/org.veil.graphite" "$DATA/plasma/desktoptheme/veil-graphite" \
         "$DATA/aurorae/themes/VeilGraphite" "$DATA/wallpapers/VeilSlate" "$CONF/Kvantum/VeilGraphite"
  plasma-apply-lookandfeel -a org.kde.breezedark.desktop 2>/dev/null || true
  echo "Undertow Graphite removed; switched back to Breeze Dark."
  exit 0
fi

echo "Installing Undertow Graphite into $DATA ..."
mkdir -p "$DATA/icons" "$DATA/color-schemes" "$DATA/plasma/look-and-feel" \
         "$DATA/plasma/desktoptheme" "$DATA/aurorae/themes" "$DATA/wallpapers" "$CONF/Kvantum"

cp -a "$SRC/icons/VeilGraphite" "$DATA/icons/"
cp -a "$SRC/color-schemes/VeilGraphite.colors" "$DATA/color-schemes/"
cp -a "$SRC/plasma/look-and-feel/org.veil.graphite" "$DATA/plasma/look-and-feel/"
cp -a "$SRC/plasma/desktoptheme/veil-graphite" "$DATA/plasma/desktoptheme/"
cp -a "$SRC/aurorae/themes/VeilGraphite" "$DATA/aurorae/themes/"
cp -a "$SRC/wallpapers/VeilSlate" "$DATA/wallpapers/"

sh "$REPO/config/includes.chroot/usr/lib/veil/build-kvantum-theme" "$CONF/Kvantum"

# Apply everything. --resetLayout replaces your panels with Undertow's taskbar.
plasma-apply-lookandfeel -a org.veil.graphite --resetLayout
plasma-apply-colorscheme VeilGraphite || true
plasma-apply-desktoptheme veil-graphite || true
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum
kwriteconfig6 --file kdeglobals --group Icons --key Theme VeilGraphite
kwriteconfig6 --file Kvantum/kvantum.kvconfig --group General --key theme VeilGraphite
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme __aurorae__svg__VeilGraphite
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || qdbus org.kde.KWin /KWin reconfigure 2>/dev/null || true

echo "Done. Log out and back in so every app picks up the Kvantum style."
echo "The SDDM login and Plymouth boot themes are system-wide; they ship in the ISO build."
