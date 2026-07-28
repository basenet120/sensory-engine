#!/bin/bash
# T03-web-ladder.sh <outdir>
# Plant GPS on a copy of fixture-master-4000.png, run bin/web-ladder.sh on it,
# assert exact widths 480/960/1600, total derivative bytes < original, ZERO
# GPS keys on every derivative, and snippet.html srcset carries all 3 widths.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T03-web-ladder.sh <outdir>}"
mkdir -p "$OUT"
SRC="$ASSETS_TEST/fixture-master-4000.png"
[ -f "$SRC" ] || { echo "FAIL: missing fixture $SRC"; exit 1; }

# --- plant GPS on a copy (image-exif-forensics.md) and verify it took ---
MASTER="$OUT/master-gps.png"
cp -f "$SRC" "$MASTER"
exiftool -q -overwrite_original -GPSLatitude=40.7 -GPSLatitudeRef=N \
  -GPSLongitude=73.9 -GPSLongitudeRef=W "$MASTER"
PLANTED=$(exiftool -a -G1 -s "$MASTER" | grep -ci gps || true)
[ "$PLANTED" -gt 0 ] || { echo "FAIL: could not plant GPS on master copy"; exit 1; }

# --- run the ladder ---
LADDER="$OUT/ladder"
rm -rf "$LADDER"; mkdir -p "$LADDER"
"$HOME/sensory-engine/bin/web-ladder.sh" "$MASTER" "$LADDER" hero >/dev/null

# --- exact derivative widths 480/960/1600 (webp + jpg at each rung) ---
for W in 480 960 1600; do
  for EXTF in webp jpg; do
    F="$LADDER/hero-${W}w.$EXTF"
    [ -f "$F" ] || { echo "FAIL: missing derivative $F"; exit 1; }
    GOT=$(magick identify -format '%w' "$F")
    [ "$GOT" -eq "$W" ] || { echo "FAIL: $F width $GOT != $W"; exit 1; }
  done
done

# --- total derivative bytes < original bytes ---
ORIG=$(stat -f %z "$MASTER")
TOTAL=0
for F in "$LADDER"/hero-*; do
  TOTAL=$((TOTAL + $(stat -f %z "$F")))
done
[ "$TOTAL" -lt "$ORIG" ] || { echo "FAIL: derivatives ${TOTAL}B >= original ${ORIG}B"; exit 1; }

# --- ZERO GPS keys on every derivative (any group, any GPS-named tag) ---
for F in "$LADDER"/hero-*; do
  GPSN=$(exiftool -a -G1 -s "$F" | grep -ci gps || true)
  [ "$GPSN" -eq 0 ] || { echo "FAIL: $F carries $GPSN GPS key(s):"; exiftool -a -G1 -s "$F" | grep -i gps; exit 1; }
done

# --- snippet.html: srcset present with all three widths ---
SNIP="$LADDER/snippet.html"
[ -f "$SNIP" ] || { echo "FAIL: snippet.html missing"; exit 1; }
grep -q 'srcset=' "$SNIP" || { echo "FAIL: snippet.html has no srcset"; exit 1; }
for W in 480 960 1600; do
  grep -q "hero-${W}w\..* ${W}w" "$SNIP" || { echo "FAIL: snippet srcset missing ${W}w entry"; exit 1; }
done

NDERIV=$(ls "$LADDER"/hero-* | wc -l | tr -d ' ')
echo "PROOF: planted $PLANTED GPS keys on master; $NDERIV derivatives at exact 480/960/1600 widths, ${TOTAL}B total < ${ORIG}B original, 0 GPS keys on all derivatives, srcset carries 480w/960w/1600w"
exit 0
