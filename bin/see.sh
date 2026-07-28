#!/bin/bash
# see.sh <file> [outdir] — universal "make it Readable" dispatcher.
# Turns any input into PNG pages / contact sheet / transcript that Claude can Read.
# Prints the list of generated files (one absolute path per line) on success.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

usage() { echo "usage: see.sh <file> [outdir]" >&2; exit 2; }
[ $# -ge 1 ] || usage
in="$1"
[ -f "$in" ] || { echo "see.sh: no such file: $in" >&2; exit 1; }
in="$(cd "$(dirname "$in")" && pwd)/$(basename "$in")"   # absolutize
stem="$(basename "$in")"; stem="${stem%.*}"
ext="$(echo "${in##*.}" | tr '[:upper:]' '[:lower:]')"
outdir="${2:-$(dirname "$in")/${stem}-see}"
mkdir -p "$outdir"
outdir="$(cd "$outdir" && pwd)"

emit() { for f in "$@"; do [ -e "$f" ] && echo "$f"; done; }

rasterize_pdf() { # $1=pdf
  pdftoppm -png -r 150 "$1" "$outdir/${stem}-page"
  emit "$outdir/${stem}-page"*.png
}

case "$ext" in
  png|jpg|jpeg|gif|webp|tif|tiff|bmp)
    out="$outdir/${stem}-see.png"
    # downscale to <=1600px on the long side; never upscale
    magick "$in" -resize '1600x1600>' "$out"
    emit "$out"
    ;;
  pdf)
    rasterize_pdf "$in"
    ;;
  pptx|ppt|odp|docx|doc|odt|rtf|xlsx|ods)
    tmpdir="$(mktemp -d /tmp/see-lo.XXXXXX)"
    "$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
      --convert-to pdf --outdir "$tmpdir" "$in" >/dev/null 2>&1
    pdf="$tmpdir/${stem}.pdf"
    [ -f "$pdf" ] || { echo "see.sh: soffice conversion failed for $in" >&2; exit 1; }
    cp "$pdf" "$outdir/${stem}-converted.pdf"
    rasterize_pdf "$outdir/${stem}-converted.pdf"
    rm -rf "$tmpdir"
    ;;
  mp4|mov|webm|mkv|avi)
    # NOTE: this brew ffmpeg 8.1.2 build has NO drawtext filter (built without freetype),
    # so timestamps are stamped with ImageMagick instead (see recipes/see-pdf.md family gotchas).
    out="$outdir/${stem}-contactsheet.png"
    interval="${SEE_SHEET_INTERVAL:-5}"   # seconds between sampled frames (fps=1/N)
    tmpdir="$(mktemp -d /tmp/see-cs.XXXXXX)"
    ffmpeg -hide_banner -loglevel error -y -i "$in" \
      -vf "fps=1/${interval},scale=480:-1" "$tmpdir/f-%03d.png"
    i=0
    for f in "$tmpdir"/f-*.png; do
      ts=$((i*interval)); i=$((i+1))
      hms=$(printf '%d:%02d:%02d' $((ts/3600)) $(((ts%3600)/60)) $((ts%60)))
      magick "$f" -font "$SENSORY_FONT" -pointsize 24 -fill white \
        -undercolor '#00000080' -annotate +10+34 "$hms" "$f"
    done
    magick montage "$tmpdir"/f-*.png -font "$SENSORY_FONT" -tile 4x4 \
      -geometry +2+2 -background black png:- | magick - -resize '1600x1600>' "$out"
    rm -rf "$tmpdir"
    emit "$out"
    ;;
  mp3|wav|m4a|aiff|aif|flac|ogg|opus)
    out="$outdir/${stem}-transcript.txt"
    python - "$in" "$out" <<'PYEOF'
import sys
from faster_whisper import WhisperModel
model = WhisperModel("tiny", compute_type="int8")
segments, info = model.transcribe(sys.argv[1], vad_filter=True)
with open(sys.argv[2], "w") as f:
    for s in segments:
        f.write(f"[{s.start:.2f} -> {s.end:.2f}] {s.text.strip()}\n")
PYEOF
    spec="$outdir/${stem}-spectrogram.png"
    wave="$outdir/${stem}-waveform.png"
    qc="$outdir/${stem}-qc.txt"
    # sox can't read every container (m4a/opus); decode once to wav for the visuals
    awav="$(mktemp /tmp/see-audio.XXXXXX).wav"
    ffmpeg -hide_banner -loglevel error -y -i "$in" "$awav"
    sox "$awav" -n spectrogram -o "$spec" -x 1024 -y 513
    if command -v audiowaveform >/dev/null 2>&1; then
      audiowaveform -q -i "$awav" -o "$wave" -w 1024 -h 300 --zoom auto
    else
      ffmpeg -hide_banner -loglevel error -y -i "$awav" \
        -lavfi "showwavespic=s=1024x300,drawbox=c=black@0:t=fill" "$wave" 2>/dev/null || \
      ffmpeg -hide_banner -loglevel error -y -i "$awav" \
        -lavfi showwavespic=s=1024x300 "$wave"
    fi
    {
      echo "== ebur128 (loudness) =="
      ffmpeg -hide_banner -i "$awav" -af ebur128=peak=true -f null - 2>&1 | grep -A16 'Summary:' | grep -Ev 'out#0|Parsed_|size='
      echo
      echo "== astats (levels) =="
      ffmpeg -hide_banner -i "$awav" -af astats -f null - 2>&1 \
        | grep -E 'RMS level|Peak level|Flat factor|Peak count|DC offset' | tail -5
    } > "$qc"
    rm -f "$awav"
    emit "$out" "$spec" "$wave" "$qc"
    ;;
  svg)
    out="$outdir/${stem}-see.png"
    rsvg-convert -w 1024 --keep-aspect-ratio "$in" -o "$out"
    emit "$out"
    ;;
  heic|heif)
    out="$outdir/${stem}-see.png"
    tmpdir="$(mktemp -d /tmp/see-heic.XXXXXX)"
    heif-convert "$in" "$tmpdir/${stem}.png" >/dev/null
    magick "$tmpdir/${stem}.png" -resize '1600x1600>' "$out"
    rm -rf "$tmpdir"
    emit "$out"
    ;;
  *)
    echo "see.sh: unsupported extension .$ext ($in)" >&2
    exit 1
    ;;
esac
