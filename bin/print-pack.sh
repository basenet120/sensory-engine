#!/bin/bash
# print-pack.sh <in.png> <outdir>
# Produces a press-ready CMYK TIFF: US Letter + 0.125in bleed on all sides,
# 300 DPI real pixels (2625x3375), sRGB -> CMYK via TWO-PROFILE conversion.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

IN="${1:?usage: print-pack.sh <in.png> <outdir>}"
OUTDIR="${2:?usage: print-pack.sh <in.png> <outdir>}"
mkdir -p "$OUTDIR"

ICC="$HOME/sensory-engine/assets/icc"
SRGB="$ICC/sRGB.icc"
# Preference order: FOGRA39 (ISOcoated_v2, basICColor build) > Generic CMYK > gs default
for c in "$ICC/ISOcoated_v2_bas.ICC" "$ICC/GenericCMYK.icc" "$ICC/gs_default_cmyk.icc"; do
  [ -f "$c" ] && CMYK="$c" && break
done
[ -n "${CMYK:-}" ] || { echo "no CMYK profile in $ICC" >&2; exit 1; }

W=2625; H=3375   # 8.75in x 11.25in @ 300dpi (Letter + 0.125in bleed each edge)
BASE="$(basename "${IN%.*}")"
OUT="$OUTDIR/${BASE}-letter-bleed-cmyk.tiff"

# Cover-fit: fill the bleed box, center-crop overflow. Then two-profile convert.
# NEVER use bare -colorspace CMYK (no rendering intent, no black generation control).
magick "$IN" \
  -resize "${W}x${H}^" -gravity center -extent "${W}x${H}" \
  -profile "$SRGB" -profile "$CMYK" \
  -density 300 -units PixelsPerInch \
  -compress lzw "$OUT"

READBACK=$(magick identify -format '%[colorspace] %wx%h %x x %y' "$OUT")
echo "wrote $OUT"
echo "readback: $READBACK  (cmyk profile: $(basename "$CMYK"))"
case "$READBACK" in
  "CMYK ${W}x${H} 300"*) ;;
  *) echo "ASSERTION FAILED: expected 'CMYK ${W}x${H} 300...'" >&2; exit 2;;
esac
