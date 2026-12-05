#!/bin/sh
# Check that every package in config/package-lists exists in this machine's
# APT sources, so a wrong name fails in seconds instead of mid-build.
# Run on the Debian 13 build machine:  sh tools/check-packages.sh
#
# Packages from Debian's contrib / non-free-firmware sections can only be checked
# if this machine lists those sections too. If it doesn't, they're reported as
# "not checked" and the build goes on: the ISO build turns those sections on itself.
cd "$(dirname "$0")/.."

has_section() { grep -rqsw "$1" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null; }
host_firmware=no; has_section non-free-firmware && host_firmware=yes
host_contrib=no;  has_section contrib && host_contrib=yes

missing=0; unchecked=0
for list in config/package-lists/*.list.chroot; do
  for pkg in $(grep -v '^\s*#' "$list" | grep -v '^\s*$'); do
    if [ -z "$(apt-cache policy "$pkg" 2>/dev/null | grep 'Candidate:' | grep -v '(none)')" ]; then
      case "$(basename "$list")" in
        firmware.list.chroot)
          if [ "$host_firmware" = no ]; then unchecked=$((unchecked + 1)); continue; fi ;;
      esac
      echo "MISSING: $pkg   (in $list)"
      missing=$((missing + 1))
    fi
  done
done

if [ "$unchecked" -gt 0 ]; then
  echo "Note: $unchecked firmware package(s) not checked: this machine doesn't list Debian's"
  echo "      'non-free-firmware' section. That's fine: the ISO build turns it on itself."
fi
if [ "$missing" -gt 0 ]; then
  echo
  echo "$missing package name(s) not found. Fix or remove them in config/package-lists/."
  echo "Tip: search for the right name with:  apt-cache search <word>"
  [ "$host_contrib" = no ] && echo "Note: this machine's APT sources don't include 'contrib' (Ruffle's helpers live there); the ISO build itself does."
  exit 1
fi
echo "All package names found."
