#!/bin/sh
# Set Undertow's version everywhere it's shown (installer, login screen, About, text login).
#   sh tools/set-version.sh 1.0.5
set -e
cd "$(dirname "$0")/.."
V="${1:?usage: set-version.sh X.Y.Z}"
echo "$V" | grep -qE '^[0-9]+\.[0-9]+(\.[0-9]+)?$' || { echo "not a version: $V" >&2; exit 2; }
B=config/includes.chroot/etc/calamares/branding/veil/branding.desc
sed -i -E "s/^(    (version|shortVersion):[[:space:]]+).*/\1$V/; s/^(    (versionedName|shortVersionedName):[[:space:]]+Undertow ).*/\1$V/" "$B"
sed -i -E "s/text: \"Undertow [0-9.]+\"/text: \"Undertow $V\"/" config/includes.chroot/usr/share/sddm/themes/veil-graphite/Main.qml
H=config/hooks/normal/0100-veil-branding.hook.chroot
sed -i -E "s/^PRETTY_NAME=\"Undertow [0-9.]+ \(/PRETTY_NAME=\"Undertow $V (/; s/^VERSION_ID=\"[0-9.]+\"/VERSION_ID=\"$V\"/; s/^VERSION=\"[0-9.]+ \(/VERSION=\"$V (/; s/^echo \"Undertow [0-9.]+/echo \"Undertow $V/" "$H"
echo "$V" > VERSION
echo "Undertow is now version $V"
grep -h "$V" "$B" "$H" config/includes.chroot/usr/share/sddm/themes/veil-graphite/Main.qml | sed 's/^/  /'
