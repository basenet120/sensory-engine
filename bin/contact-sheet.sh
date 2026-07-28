#!/bin/bash
# contact-sheet.sh <video> <out.png> [interval_seconds]
# Fixed-interval contact sheet: one frame every N seconds (default 5), burned
# yellow HH:MM:SS timestamps on a black box, 480px-wide tiles, 4x4 grid.
#
# GOTCHA (this Mac): the brew ffmpeg 8.1.2 build has NO drawtext and NO
# subtitles/libass filter (not built with freetype). Timestamps are therefore
# burned per-frame with ImageMagick, and the grid is assembled with
# `magick montage` instead of ffmpeg's tile filter. Frame times are recovered
# from the fps filter's output cadence: frame k (1-based) ~= (k-1)*INTERVAL s.
#
# Legibility limits: keep sheets <= ~2000px on the long edge and <= 4x4 tiles
# of ~480px each. For long videos raise the interval or emit SEVERAL sheets
# (segment the video first) — several sheets beat one giant unreadable one.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

VIDEO="${1:?usage: contact-sheet.sh <video> <out.png> [interval]}"
OUT="${2:?usage: contact-sheet.sh <video> <out.png> [interval]}"
INTERVAL="${3:-5}"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/sheet.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

# 1) extract one 480px-wide frame every INTERVAL seconds
ffmpeg -y -v error -i "$VIDEO" -vf "fps=1/${INTERVAL},scale=480:-1" "$TMP/f%04d.png"

# 2) burn timestamp onto each frame (yellow on translucent black box)
k=0
for f in "$TMP"/f*.png; do
  t=$((k * INTERVAL)); k=$((k + 1))
  ts=$(printf '%02d:%02d:%02d' $((t/3600)) $((t%3600/60)) $((t%60)))
  magick "$f" -font "$SENSORY_FONT" -pointsize 26 \
    -fill yellow -undercolor 'rgba(0,0,0,0.6)' -gravity SouthWest \
    -annotate +8+8 " $ts " "$f"
done

# 3) montage into a 4x4 grid (extra frames flow onto more rows; cap your
#    inputs to 16 per sheet for legibility)
# -font is REQUIRED even with no labels: montage errors out ("unable to read
# font `'") on this Mac when it cannot resolve a default font.
magick montage -font "$SENSORY_FONT" "$TMP"/f*.png -tile 4x4 -geometry +4+4 -background black "$OUT"
echo "wrote $OUT"
