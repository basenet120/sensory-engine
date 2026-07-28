#!/bin/bash
# audiogram.sh <audio> <cover.png> <out.mp4> [WxH]
# Static cover + live waveform (bottom third, showwaves line mode) video for
# social. Default 1080x1080. -shortest and -pix_fmt yuv420p are MANDATORY:
# -loop 1 renders forever without -shortest; players break without yuv420p.
set -euo pipefail
source "$HOME/sensory-engine/audio/bin/env.sh"

AUD="${1:?usage: audiogram.sh <audio> <cover.png> <out.mp4> [WxH]}"
COVER="${2:?cover.png}"
OUTMP4="${3:?out.mp4}"
SIZE="${4:-1080x1080}"
W=${SIZE%x*}; H=${SIZE#*x}
WH=$((H/3))          # waveform height: bottom third
WY=$((H-WH))

ffmpeg -y -v error -loop 1 -i "$COVER" -i "$AUD" -filter_complex "
[0:v]scale=${W}:${H}:force_original_aspect_ratio=increase,crop=${W}:${H}[bg];
[1:a]aformat=channel_layouts=mono,showwaves=s=${W}x${WH}:mode=line:colors=white:rate=25[wav];
[bg][wav]overlay=0:${WY}:format=auto[v]
" -map "[v]" -map 1:a -c:v libx264 -preset veryfast -crf 20 -r 25 \
  -pix_fmt yuv420p -c:a aac_at -b:a 128k -shortest "$OUTMP4"

"$AUDIO/bin/verify_audio.sh" "$OUTMP4" 0.5
ffprobe -v error -select_streams v:0 \
  -show_entries stream=codec_name,pix_fmt,width,height -of csv=p=0 "$OUTMP4"
echo "PROOF: audiogram $OUTMP4"
