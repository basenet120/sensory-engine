#!/bin/bash
# T10-audiogram.sh <outdir> — piper narration -> whisper SRT -> 1080x1080 audiogram
# -> burned captions via magick-PNG overlay substitution (NO libass in this ffmpeg).
# Follows audio/recipes/deliver-audiogram.md, deliver-captions.md,
# $HOME/sensory-engine/recipes/video-subtitles.md.
set -euo pipefail
source "$HOME/sensory-engine/audio/bin/env.sh"

OUT="${1:?usage: bash T10-audiogram.sh <outdir>}"
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
fail() { echo "FAIL(T10): $*" >&2; exit 1; }

PIPER_VOICE="$AUDIO/assets/models/piper/en_US-lessac-medium.onnx"
[ -f "$PIPER_VOICE" ] || fail "piper voice missing: $PIPER_VOICE"

# ---- 1) Narration fixture (fresh each run) -----------------------------------
printf '%s ' \
  "The sensory engine renders sound as moving pictures." \
  "Captions appear over the waveform while the narrator speaks." \
  "This audiogram proves the pipeline end to end." \
  | piper -m "$PIPER_VOICE" -f "$OUT/narration.wav" >/dev/null 2>&1
"$AUDIO/bin/verify_audio.sh" "$OUT/narration.wav" 3 >/dev/null || fail "narration fixture bad"
ADUR=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$OUT/narration.wav")

# ---- 2) Whisper -> SRT (ASR canon: 16 kHz mono in) ---------------------------
ffmpeg -y -v error -i "$OUT/narration.wav" -ac 1 -ar "$ASR_RATE" "$OUT/narration-16k.wav"
"$VENV_AUDIO/bin/python" "$AUDIO/bin/whisper_to_srt.py" "$OUT/narration-16k.wav" "$OUT/captions" \
  || fail "whisper_to_srt.py failed"
[ -s "$OUT/captions.srt" ] || fail "captions.srt missing"
grep -qiE 'sensory|waveform|audiogram|caption' "$OUT/captions.srt" \
  || fail "SRT transcript missing every expected keyword"

# ---- 3) Cover + audiogram ----------------------------------------------------
$IM -size 1080x1080 gradient:'#0f2027'-'#2c5364' \
  -font "$SENSORY_FONT" -pointsize 84 -fill white -gravity center \
  -annotate +0-220 "GAUNTLET T10" "$OUT/cover.png"
"$AUDIO/bin/audiogram.sh" "$OUT/narration.wav" "$OUT/cover.png" "$OUT/audiogram.mp4" 1080x1080 \
  || fail "audiogram.sh failed"

# ---- 4) Burn SRT cues as magick caption PNG overlays -------------------------
# Parse SRT -> "start|end|text" lines
CUELIST=$("$VENV_AUDIO/bin/python" - "$OUT/captions.srt" <<'EOF'
import sys
def sec(ts):
    h, m, rest = ts.split(":"); s, ms = rest.split(",")
    return int(h)*3600 + int(m)*60 + int(s) + int(ms)/1000
for block in open(sys.argv[1]).read().strip().split("\n\n"):
    lines = block.splitlines()
    a, b = lines[1].split(" --> ")
    print(f"{sec(a)}|{sec(b)}|{' '.join(lines[2:])}")
EOF
)
[ -n "$CUELIST" ] || fail "no cues parsed from SRT"

INPUTS=(-i "$OUT/audiogram.mp4")
FC=""; PREV="0:v"; i=0
MIDT=""
while IFS='|' read -r A B TXT; do
  i=$((i+1))
  SAFE=$(printf '%s' "$TXT" | tr -d '"\\' )
  $IM -background 'rgba(0,0,0,0.6)' -fill white -font "$SENSORY_FONT" \
    -pointsize 56 -size 900x caption:"$SAFE" \
    -bordercolor 'rgba(0,0,0,0.6)' -border 20 "$OUT/cue$i.png"
  INPUTS+=(-i "$OUT/cue$i.png")
  FC+="[$PREV][$i:v]overlay=(W-w)/2:H-h-60:enable='between(t,$A,$B)'[v$i];"
  PREV="v$i"
  [ -z "$MIDT" ] && MIDT=$(python3 -c "print(($A+$B)/2)")  # mid of FIRST cue
done <<< "$CUELIST"
NCUES=$i
FC=${FC%;}
ffmpeg -y -v error "${INPUTS[@]}" -filter_complex "$FC" \
  -map "[$PREV]" -map 0:a -c:v libx264 -crf 20 -preset veryfast -pix_fmt yuv420p \
  -c:a copy "$OUT/audiogram-captioned.mp4" || fail "caption overlay encode failed"

# ---- 5) Mechanical assertions ------------------------------------------------
FINAL="$OUT/audiogram-captioned.mp4"
read -r VCODEC PIXFMT <<< "$(ffprobe -v error -select_streams v:0 \
  -show_entries stream=codec_name,pix_fmt -of csv=p=0 "$FINAL" | tr ',' ' ')"
[ "$VCODEC" = "h264" ] || fail "video codec '$VCODEC' != h264"
[ "$PIXFMT" = "yuv420p" ] || fail "pix_fmt '$PIXFMT' != yuv420p"
ACODEC=$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of csv=p=0 "$FINAL")
[ "$ACODEC" = "aac" ] || fail "audio codec '$ACODEC' != aac"
VDUR=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$FINAL")
python3 -c "import sys; sys.exit(0 if abs($VDUR-$ADUR) <= 0.3 else 1)" \
  || fail "container duration $VDUR vs audio $ADUR (> 0.3s apart)"

# extract mid-cue frame from captioned AND from plain audiogram at the same t
ffmpeg -y -v error -ss "$MIDT" -i "$FINAL" -frames:v 1 "$OUT/captioned-frame.png"
ffmpeg -y -v error -ss "$MIDT" -i "$OUT/audiogram.mp4" -frames:v 1 "$OUT/plain-frame.png"
[ -s "$OUT/captioned-frame.png" ] || fail "frame extraction failed"

# (a) frame differs from raw cover (waveform + caption present)
AE_COVER=$($IM compare -metric AE "$OUT/captioned-frame.png" "$OUT/cover.png" null: 2>&1 | awk '{print $1; exit}' || true)
python3 -c "import sys; sys.exit(0 if float('$AE_COVER') > 1000 else 1)" \
  || fail "captioned frame vs cover AE=$AE_COVER (<= 1000)"
# (b) frame differs from the UNCAPTIONED audiogram frame at the same t.
#     Calibrated: pure x264 re-encode noise at fuzz 8% measures AE ~1.6e4 on this
#     box; the caption banner measures ~2.5e9. Threshold 1e6 sits between them,
#     so this fails if the caption is genuinely absent.
AE_CAP=$($IM compare -metric AE -fuzz 8% "$OUT/captioned-frame.png" "$OUT/plain-frame.png" null: 2>&1 | awk '{print $1; exit}' || true)
python3 -c "import sys; sys.exit(0 if float('$AE_CAP') > 1e6 else 1)" \
  || fail "caption not visible: captioned vs plain frame AE=$AE_CAP (<= 1e6)"

echo "PROOF: T10 audiogram — $NCUES cues burned, h264/yuv420p/aac, dur $VDUR~$ADUR, frame@${MIDT}s AE(cover)=$AE_COVER AE(caption)=$AE_CAP -> $OUT/captioned-frame.png"
exit 0
