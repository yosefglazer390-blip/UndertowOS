#!/bin/sh
# Build a signed Undertow update bundle (run by GitHub Actions on every release tag).
#   sh tools/make-update.sh 1.0.5 out/        (needs the signing key in gpg)
# Writes: undertow-update-1.0.5.tar.xz, its .sig, and latest.json
set -e
cd "$(dirname "$0")/.."
V="${1:?usage: make-update.sh VERSION OUTDIR}"; OUT="${2:-out}"
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
B="$W/undertow-update-$V"
mkdir -p "$B/hooks"
# 1) every Undertow file, as it lands on the system
cp -a config/includes.chroot "$B/files"
chmod -R a+rX "$B/files"
find "$B/files/usr/bin" "$B/files/usr/lib/veil" -type f -exec chmod 755 {} + 2>/dev/null || true
# 2) packages Undertow needs (only missing ones get installed)
grep -hv '^\s*#' config/package-lists/veil-desktop.list.chroot | grep -v '^\s*$' > "$B/packages.txt"
# 3) the build steps that set things up (re-run safely on an installed system)
for h in config/hooks/normal/*.hook.chroot; do cp "$h" "$B/hooks/"; done
chmod 755 "$B"/hooks/*
echo "$V" > "$B/VERSION"
awk -v v="## Undertow $V" 'index($0, v) == 1 {on=1; next} on && /^## / {exit} on' README.md > "$B/NOTES.md"
# 4) pack, checksum, sign
( cd "$W" && tar -cJf "$OUT/undertow-update-$V.tar.xz" "undertow-update-$V" )
SHA=$(sha256sum "$OUT/undertow-update-$V.tar.xz" | cut -d' ' -f1)
gpg --batch --yes --detach-sign -o "$OUT/undertow-update-$V.tar.xz.sig" "$OUT/undertow-update-$V.tar.xz"
NOTES=$(python3 -c 'import json,sys; print(json.dumps(open(sys.argv[1]).read().strip()))' "$B/NOTES.md")
cat > "$OUT/latest.json" <<J
{"version": "$V", "file": "undertow-update-$V.tar.xz", "sha256": "$SHA", "notes": $NOTES}
J
echo "made $OUT/undertow-update-$V.tar.xz ($(du -h "$OUT/undertow-update-$V.tar.xz" | cut -f1))"
