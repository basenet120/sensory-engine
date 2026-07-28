#!/bin/bash
# T07-interpretation — four keyless senses: OCR round-trip, ffprobe duration,
# GPS forensics strip (orient-then-strip), faster-whisper transcription.
# usage: bash T07-interpretation.sh <outdir>
set -u -o pipefail
. "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T07-interpretation.sh <outdir>}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"   # resolve symlinks (/tmp -> /private/tmp): leptonica/tesseract chokes on symlinked abs paths
fail() { echo "FAIL: $*" >&2; exit 1; }

# ---------------------------------------------------------------- (a) OCR
SENTENCE="The obsidian lighthouse blinks twice at midnight."
cat > "$OUT/sentinel.html" <<HTML
<html><body style="font-family: Helvetica, Arial, sans-serif;">
<h1 style="font-size:28pt;">Sensory Engine sentinel</h1>
<p style="font-size:20pt;">$SENTENCE</p>
</body></html>
HTML

DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib "$VENV/bin/python" -m weasyprint \
  "$OUT/sentinel.html" "$OUT/sentinel.pdf" \
  || fail "weasyprint (venv module) could not build sentinel.pdf"
[ -s "$OUT/sentinel.pdf" ] || fail "sentinel.pdf empty"

rm -f "$OUT"/sentinel-300-*.png
pdftoppm -png -r 300 "$OUT/sentinel.pdf" "$OUT/sentinel-300" || fail "pdftoppm rasterize failed"
PAGE1=$(ls "$OUT"/sentinel-300-*.png 2>/dev/null | head -1)
[ -n "$PAGE1" ] || fail "no rasterized page from pdftoppm"

tesseract "$PAGE1" "$OUT/ocr" --oem 1 --psm 3 2>/dev/null || fail "tesseract failed"
"$VENV/bin/python" - "$OUT/ocr.txt" "$SENTENCE" <<'PY' || fail "OCR text does not contain the exact sentinel sentence"
import re, sys
norm = re.sub(r'\s+', ' ', open(sys.argv[1]).read())
assert sys.argv[2] in norm, f"sentinel missing in OCR: {norm[:300]!r}"
print(f"[T07] OCR ok: {sys.argv[2]!r} recovered")
PY

# ---------------------------------------------------------------- (b) ffprobe duration
ffprobe -v error -print_format json -show_format "$ASSETS_TEST/fixture-30s.mp4" \
  > "$OUT/ffprobe-30s.json" || fail "ffprobe failed on fixture-30s.mp4"
"$VENV/bin/python" - "$OUT/ffprobe-30s.json" <<'PY' || fail "fixture-30s.mp4 duration not within 30.0 +/- 0.5s"
import json, sys
d = float(json.load(open(sys.argv[1]))["format"]["duration"])
assert abs(d - 30.0) <= 0.5, f"duration {d}"
print(f"[T07] duration ok: {d:.3f}s (within 30.0 +/- 0.5)")
PY

# ---------------------------------------------------------------- (c) GPS plant -> orient -> strip
magick "$ASSETS_TEST/fixture-master-4000.png" -resize 960x640! "$OUT/gps-test.jpg" \
  || fail "could not build 960x640 JPEG test copy"
exiftool -overwrite_original -q \
  -GPSLatitude=40.7 -GPSLatitudeRef=N -GPSLongitude=73.9 -GPSLongitudeRef=W \
  -Orientation#=6 "$OUT/gps-test.jpg" || fail "exiftool could not plant GPS/orientation"

# evidence: GPS + rotation tag really present before the strip
exiftool -GPS:all -Orientation "$OUT/gps-test.jpg" > "$OUT/exif-before.txt"
grep -q "GPS Latitude" "$OUT/exif-before.txt" || fail "GPS plant did not take"
grep -q "Rotate 90 CW" "$OUT/exif-before.txt" || fail "orientation plant did not take"

# correct order: bake orientation into pixels FIRST, strip SECOND
magick "$OUT/gps-test.jpg" -auto-orient "$OUT/safe.jpg" || fail "auto-orient failed"
exiftool -overwrite_original -q -all= "$OUT/safe.jpg" || fail "metadata strip failed"

GPSLINES=$(exiftool -GPS:all "$OUT/safe.jpg" | wc -l | tr -d ' ')
[ "$GPSLINES" -eq 0 ] || { exiftool -GPS:all "$OUT/safe.jpg"; fail "safe.jpg still carries $GPSLINES GPS key(s)"; }
DIMS=$(magick identify -format '%wx%h' "$OUT/safe.jpg")
[ "$DIMS" = "640x960" ] || fail "orientation not baked upright: safe.jpg is $DIMS, expected 640x960"
exiftool -GPS:all -Orientation "$OUT/safe.jpg" > "$OUT/exif-after.txt"
echo "[T07] GPS strip ok: 0 GPS keys, pixels upright at $DIMS"

# ---------------------------------------------------------------- (d) faster-whisper
"$VENV/bin/python" - "$ASSETS_TEST/fixture-speech.wav" "$OUT/transcript.txt" <<'PY' || fail "faster-whisper transcript missing 'kingfisher'"
import sys
from faster_whisper import WhisperModel
model = WhisperModel("tiny", compute_type="int8")
segments, info = model.transcribe(sys.argv[1])
lines = [f"[{s.start:.2f} -> {s.end:.2f}] {s.text.strip()}" for s in segments]
text = "\n".join(lines)
open(sys.argv[2], "w").write(text + "\n")
assert "kingfisher" in text.lower(), f"transcript: {text!r}"
print(f"[T07] transcription ok ({len(lines)} segments, lang={info.language})")
PY

echo "PROOF: OCR sentinel exact-match, fixture duration 30.0+/-0.5s via ffprobe JSON, GPS stripped with orientation baked (640x960, 0 GPS keys), 'kingfisher' transcribed by faster-whisper tiny/int8"
exit 0
