#!/bin/sh
# Build the offline Undertow update: one file to put on a USB stick for a computer with no
# internet. Run by GitHub Actions right after make-update.sh, on the same version.
#   sh tools/make-offline-update.sh 1.0.35 out/      (needs docker, and the signing key in gpg)
# Writes out/undertow-offline-1.0.35.tar, which holds:
#   undertow-update-1.0.35.tar.xz (+ .sig)   the normal signed update
#   undertow-debs-1.0.35.tar (+ .sig)        the programs this update adds since the first
#                                            Undertow release, with everything they need,
#                                            as a small package store apt can install from
#   READ-ME.txt
# The packages are fetched inside a Debian 13 container, so they match Undertow exactly.
set -e
cd "$(dirname "$0")/.."
V="${1:?usage: make-offline-update.sh VERSION OUTDIR}"; OUT="${2:-out}"
OUT=$(cd "$OUT" && pwd)
[ -f "$OUT/undertow-update-$V.tar.xz" ] && [ -f "$OUT/undertow-update-$V.tar.xz.sig" ] \
  || { echo "run tools/make-update.sh $V first" >&2; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
lists() { grep -hv '^\s*#' "$@" | sed 's/\s*#.*//; s/\s\+$//' | grep -v '^\s*$' | sort -u; }

# 1) what the oldest Undertow release already had (every list that went into its ISO)
BASE_TAG="${UNDERTOW_BASE_TAG:-$(git tag -l 'v*' --sort=v:refname | head -n1)}"
if [ -n "$BASE_TAG" ]; then
  for f in $(git ls-tree --name-only "$BASE_TAG" config/package-lists/ | grep '\.list\.chroot$'); do
    git show "$BASE_TAG:$f"
  done > "$W/base-raw"
  echo "Comparing with $BASE_TAG"
else
  echo "No earlier release tag found: bundling every Undertow program"
  : > "$W/base-raw"
fi
lists "$W/base-raw" > "$W/base.txt"
lists config/package-lists/veil-desktop.list.chroot > "$W/now.txt"
comm -13 "$W/base.txt" "$W/now.txt" > "$W/new.txt"
echo "Programs added since then: $(tr '\n' ' ' < "$W/new.txt")"

# 2) fetch them, and everything they depend on, in Debian 13
mkdir -p "$W/debs"
if [ -s "$W/new.txt" ]; then
  cp "$W/new.txt" "$W/debs/.want"
  cat > "$W/fetch.sh" <<'F'
set -e
export DEBIAN_FRONTEND=noninteractive
cd /w/debs
apt-get update -qq
apt-get install -y -qq --no-install-recommends apt-utils >/dev/null
# the whole dependency tree (without recommends, as Undertow installs), real packages only
apt-cache depends --recurse --no-recommends --no-suggests --no-conflicts --no-breaks \
  --no-replaces --no-enhances $(cat .want) 2>/dev/null \
  | grep -v '^ ' | grep -v '^<' | sort -u > .all
for p in $(cat .all); do apt-get download -qq "$p" 2>/dev/null || echo "  (no package for $p)"; done
apt-ftparchive packages . > Packages
apt-ftparchive release . > Release
gzip -k9 Packages
rm -f .want .all
echo "fetched $(ls *.deb | wc -l) packages, $(du -sh . | cut -f1)"
F
  docker run --rm -v "$W:/w" debian:trixie sh /w/fetch.sh
  sudo chown -R "$(id -u):$(id -g)" "$W/debs" 2>/dev/null || true
else
  : > "$W/debs/Packages"; gzip -k9 "$W/debs/Packages"
fi

# 3) sign the package store, then pack everything into one file
B="$W/offline"; mkdir -p "$B"
( cd "$W" && tar -cf "$B/undertow-debs-$V.tar" debs )
gpg --batch --yes --detach-sign -o "$B/undertow-debs-$V.tar.sig" "$B/undertow-debs-$V.tar"
cp "$OUT/undertow-update-$V.tar.xz" "$OUT/undertow-update-$V.tar.xz.sig" "$B/"
cat > "$B/READ-ME.txt" <<T
Undertow $V, for computers without internet

1. Copy this whole file (undertow-offline-$V.tar) onto a USB stick, as it is.
   Don't unpack it.
2. Plug the stick into the Undertow computer. Undertow notices the update and
   offers to install it. Click Install and type your password.
3. Restart when it says it's done.

Everything inside is signed with Undertow's key. Undertow checks the signature,
and refuses anything that isn't genuine.
T
( cd "$B" && tar -cf "$OUT/undertow-offline-$V.tar" READ-ME.txt "undertow-update-$V.tar.xz" \
    "undertow-update-$V.tar.xz.sig" "undertow-debs-$V.tar" "undertow-debs-$V.tar.sig" )
echo "made $OUT/undertow-offline-$V.tar ($(du -h "$OUT/undertow-offline-$V.tar" | cut -f1))"
