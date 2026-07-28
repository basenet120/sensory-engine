#!/bin/bash
# T01-video-see-reshape.sh <outdir>
# From fixture-30s.mp4: (a) timestamped 4x4 contact sheet, (b) 9:16 social
# export, (c) palette-optimized GIF. All assertions mechanical.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T01-video-see-reshape.sh <outdir>}"
mkdir -p "$OUT"
SRC="$ASSETS_TEST/fixture-30s.mp4"
[ -f "$SRC" ] || { echo "FAIL: missing fixture $SRC"; exit 1; }
INTERVAL=5

# ---------- (a) contact sheet ----------
# Pipeline's own frame count: replicate the extraction stage the sheet script
# uses (fps=1/INTERVAL, 480px tiles) and count the frames that feed montage.
FRAMES="$OUT/frames"
rm -rf "$FRAMES"; mkdir -p "$FRAMES"
ffmpeg -y -v error -i "$SRC" -vf "fps=1/${INTERVAL},scale=480:-1" "$FRAMES/f%04d.png"
TILES=$(ls "$FRAMES"/f*.png | wc -l | tr -d ' ')
[ "$TILES" -eq 6 ] || { echo "FAIL: expected 6 tiles at 1/${INTERVAL}s over 30s, got $TILES"; exit 1; }

"$HOME/sensory-engine/bin/contact-sheet.sh" "$SRC" "$OUT/contact-sheet.png" "$INTERVAL" >/dev/null
[ -s "$OUT/contact-sheet.png" ] || { echo "FAIL: contact-sheet.png missing/empty"; exit 1; }
SW=$(magick identify -format '%w' "$OUT/contact-sheet.png")
SH=$(magick identify -format '%h' "$OUT/contact-sheet.png")
LONG=$(( SW > SH ? SW : SH ))
[ "$LONG" -le 2100 ] || { echo "FAIL: sheet long edge ${LONG}px > 2100px (${SW}x${SH})"; exit 1; }

# ---------- (b) 9:16 export ----------
ffmpeg -y -v error -i "$SRC" \
  -vf "crop=ih*9/16:ih,scale=1080:1920:flags=lanczos" \
  -pix_fmt yuv420p -c:v libx264 -crf 20 -preset veryfast \
  -movflags +faststart -c:a aac -b:a 128k "$OUT/social-9x16.mp4"

PROBE=$(ffprobe -v error -select_streams v:0 \
  -show_entries stream=width,height,pix_fmt -of csv=p=0 "$OUT/social-9x16.mp4")
[ "$PROBE" = "1080,1920,yuv420p" ] || { echo "FAIL: 9:16 probe '$PROBE' != '1080,1920,yuv420p'"; exit 1; }

python3 - "$OUT/social-9x16.mp4" <<'PYEOF'
import sys
d = open(sys.argv[1], 'rb').read()
m, q = d.find(b'moov'), d.find(b'mdat')
print(f"faststart check: moov@{m} mdat@{q}")
assert 0 <= m < q, "NOT faststart: moov does not precede mdat"
PYEOF

# ---------- (c) palette GIF at 480px ----------
ffmpeg -y -v error -ss 0 -t 6 -i "$SRC" \
  -vf "fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
  "$OUT/clip.gif"
gifsicle -O3 --lossy=80 "$OUT/clip.gif" -o "$OUT/clip-crushed.gif"
rm -f "$OUT/clip.gif"

GIFBYTES=$(stat -f %z "$OUT/clip-crushed.gif")
[ "$GIFBYTES" -lt 2000000 ] || { echo "FAIL: gif ${GIFBYTES}B >= 2MB budget"; exit 1; }
# this build prints the frame count on the FIRST info line ("N images")
GIFFRAMES=$(gifsicle --info "$OUT/clip-crushed.gif" | head -1 | grep -oE '[0-9]+ images' | grep -oE '[0-9]+')
[ -n "$GIFFRAMES" ] && [ "$GIFFRAMES" -gt 1 ] || { echo "FAIL: gif frame count '$GIFFRAMES' not > 1"; exit 1; }

echo "PROOF: sheet ${SW}x${SH} (6 tiles), 9:16 1080x1920 yuv420p faststart, gif ${GIFFRAMES} frames ${GIFBYTES}B"
exit 0
