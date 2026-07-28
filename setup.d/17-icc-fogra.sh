#!/bin/bash
# 17-icc-fogra.sh — real FOGRA39 CMYK profile: ISOcoated_v2_bas.ICC (idempotent).
# Source: Debian main icc-profiles-free_2.4_all.deb (basICColor printing2009 set,
# Zlib license, DFSG-free/redistributable). eci.org serves HTML placeholders for
# its own zips, so this is the verified $0 lane. macOS bsdtar reads .deb natively.
set -u
ENGINE="$HOME/sensory-engine"
ICC_DIR="$ENGINE/assets/icc"
TARGET="$ICC_DIR/ISOcoated_v2_bas.ICC"
EXPECT_SHA="7cdd1a643a1703fe62c30cd0cd2aba0fb01ae8d5a1ac985c8f8964ff73e4fae0"
EXPECT_SIZE=1052608

# --- skip when present and sane ---
if [ -f "$TARGET" ] && [ "$(stat -f%z "$TARGET")" -eq "$EXPECT_SIZE" ]; then
  echo "[17-icc-fogra] ISOcoated_v2_bas.ICC already present"
  echo "[17-icc-fogra] OK"
  exit 0
fi

mkdir -p "$ICC_DIR"
WORK="$(mktemp -d /tmp/icc-fogra.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

DEB="$WORK/icc-profiles-free.deb"
URLS=(
  "http://ftp.us.debian.org/debian/pool/main/i/icc-profiles-free/icc-profiles-free_2.4_all.deb"
  "http://deb.debian.org/debian/pool/main/i/icc-profiles-free/icc-profiles-free_2.4_all.deb"
  "http://ftp.de.debian.org/debian/pool/main/i/icc-profiles-free/icc-profiles-free_2.4_all.deb"
)
ok=0
for u in "${URLS[@]}"; do
  echo "[17-icc-fogra] fetching $u"
  if curl -fsSL --connect-timeout 15 -o "$DEB" "$u"; then ok=1; break; fi
done
[ "$ok" = 1 ] || { echo "[17-icc-fogra] all mirrors failed"; exit 1; }

( cd "$WORK" && tar -xf "$DEB" && tar -xf data.tar.* ./usr/share/color/icc/ISOcoated_v2_bas.ICC ) \
  || { echo "[17-icc-fogra] extract failed"; exit 1; }

SRC="$WORK/usr/share/color/icc/ISOcoated_v2_bas.ICC"
[ -f "$SRC" ] || { echo "[17-icc-fogra] profile not found in deb"; exit 1; }
file "$SRC" | grep -q "color profile" || { echo "[17-icc-fogra] not an ICC profile: $(file "$SRC")"; exit 1; }
GOT_SHA="$(shasum -a 256 "$SRC" | awk '{print $1}')"
[ "$GOT_SHA" = "$EXPECT_SHA" ] || { echo "[17-icc-fogra] sha256 mismatch: $GOT_SHA"; exit 1; }

cp "$SRC" "$TARGET"
echo "[17-icc-fogra] installed $TARGET ($(stat -f%z "$TARGET") bytes)"
echo "[17-icc-fogra] OK"
exit 0
