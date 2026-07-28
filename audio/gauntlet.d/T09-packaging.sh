#!/bin/bash
# T09-packaging.sh <outdir> — podcast mp3 (ID3 CHAP) + m4b audiobook + waveform assets.
# Follows audio/recipes/deliver-podcast.md, deliver-audiobook.md, deliver-waveform-assets.md.
set -euo pipefail
source "$HOME/sensory-engine/audio/bin/env.sh"

OUT="${1:?usage: bash T09-packaging.sh <outdir>}"
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
fail() { echo "FAIL(T09): $*" >&2; exit 1; }

PIPER_VOICE="$AUDIO/assets/models/piper/en_US-lessac-medium.onnx"
[ -f "$PIPER_VOICE" ] || fail "piper voice missing: $PIPER_VOICE"

# ---- 1) Synthesize three chapter wavs (fresh every run) -----------------------
CH="$OUT/chapters"; rm -rf "$CH"; mkdir -p "$CH"
echo "Welcome to the gauntlet podcast, a working test of the auditory engine." \
  | piper -m "$PIPER_VOICE" -f "$CH/01-intro.wav" >/dev/null 2>&1
echo "Chapter two examines packaging, chapter markers, and identification tags." \
  | piper -m "$PIPER_VOICE" -f "$CH/02-packaging.wav" >/dev/null 2>&1
echo "Finally we close the book and verify every chapter boundary." \
  | piper -m "$PIPER_VOICE" -f "$CH/03-closing.wav" >/dev/null 2>&1
for f in "$CH"/0*.wav; do "$AUDIO/bin/verify_audio.sh" "$f" 1 >/dev/null || fail "piper fixture bad: $f"; done

dur() { ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$1"; }
D1=$(dur "$CH/01-intro.wav"); D2=$(dur "$CH/02-packaging.wav"); D3=$(dur "$CH/03-closing.wav")
B2=$(python3 -c "print($D1)"); B3=$(python3 -c "print($D1+$D2)"); TOT=$(python3 -c "print($D1+$D2+$D3)")

# concat chapters -> single voice wav (same format: 22050 mono s16, sox -b 16)
sox -b 16 "$CH/01-intro.wav" "$CH/02-packaging.wav" "$CH/03-closing.wav" "$OUT/voice.wav"
"$AUDIO/bin/verify_audio.sh" "$OUT/voice.wav" 3 >/dev/null || fail "concat voice.wav bad"

printf '0\tIntro\n%s\tPackaging\n%s\tClosing\n' "$B2" "$B3" > "$OUT/chapters.tsv"

# ---- 2) podcast-pack.sh -> mp3 with ID3 CHAP frames ---------------------------
PACK="$OUT/pack"; rm -rf "$PACK"
"$AUDIO/bin/podcast-pack.sh" "$OUT/voice.wav" "Gauntlet T09" "$PACK" "$OUT/chapters.tsv" \
  || fail "podcast-pack.sh failed"
[ -s "$PACK/episode.mp3" ] || fail "episode.mp3 missing"
[ -s "$PACK/cover.png" ] || fail "cover.png missing"

# CHAP readback via mutagen (never trust the writer) — boundaries within ±200 ms
"$VENV_AUDIO/bin/python" - "$PACK/episode.mp3" "$B2" "$B3" "$TOT" <<'EOF' || fail "ID3 CHAP readback assertion"
import sys
from mutagen.id3 import ID3
from mutagen.mp3 import MP3
mp3, b2, b3, tot = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
tags = ID3(mp3)
chaps = sorted(tags.getall("CHAP"), key=lambda c: c.start_time)
assert len(chaps) == 3, f"expected 3 CHAP frames, got {len(chaps)}"
mp3dur = MP3(mp3).info.length
exp_starts = [0.0, b2, b3]
exp_ends   = [b2, b3, min(tot, mp3dur)]  # last end clamps to mp3 duration
TOL = 0.200
for c, es, ee in zip(chaps, exp_starts, exp_ends):
    s, e = c.start_time/1000.0, c.end_time/1000.0
    assert abs(s-es) <= TOL, f"CHAP {c.element_id} start {s} vs {es}"
    assert abs(e-ee) <= TOL, f"CHAP {c.element_id} end {e} vs {ee}"
tocs = tags.getall("CTOC")
assert tocs and len(tocs[0].child_element_ids) == 3, "CTOC missing or wrong child count"
print(f"CHAP ok: {[ (c.start_time, c.end_time) for c in chaps ]} ms, mp3dur={mp3dur:.3f}")
EOF

# ---- 3) make-audiobook.sh -> m4b with mp4 chapters ----------------------------
rm -f "$OUT/book.m4b"
"$AUDIO/bin/make-audiobook.sh" "$CH" "$OUT/book.m4b" || fail "make-audiobook.sh failed"
ACODEC=$(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of csv=p=0 "$OUT/book.m4b")
[ "$ACODEC" = "aac" ] || fail "m4b audio codec '$ACODEC' != aac"
ffprobe -v error -show_chapters -of json "$OUT/book.m4b" > "$OUT/book-chapters.json"
python3 - "$OUT/book-chapters.json" "$B2" "$B3" "$TOT" <<'EOF' || fail "m4b chapter assertion"
import json, sys
d = json.load(open(sys.argv[1]))
b2, b3, tot = map(float, sys.argv[2:5])
ch = d["chapters"]
assert len(ch) == 3, f"expected 3 m4b chapters, got {len(ch)}"
exp = [(0.0, b2), (b2, b3), (b3, tot)]
TOL = 0.200
for c, (es, ee) in zip(ch, exp):
    s, e = float(c["start_time"]), float(c["end_time"])
    assert abs(s-es) <= TOL, f"chapter start {s} vs {es}"
    assert abs(e-ee) <= TOL, f"chapter end {e} vs {ee}"
titles = [c["tags"]["title"] for c in ch]
assert titles == ["01-intro", "02-packaging", "03-closing"], titles
print("m4b chapters ok:", [(c["start_time"], c["end_time"]) for c in ch])
EOF

# ---- 4) audiowaveform PNG + JSON peaks ---------------------------------------
audiowaveform -q -i "$OUT/voice.wav" -o "$OUT/waveform.png" \
  --pixels-per-second 100 --width 1000 --height 200 \
  --background-color FFFFFF00 --waveform-color 1a2a6cff || fail "audiowaveform png"
IDENT=$(magick identify "$OUT/waveform.png")
echo "$IDENT" | grep -q " PNG " || fail "waveform.png not a PNG: $IDENT"
echo "$IDENT" | grep -q " 1000x200 " || fail "waveform.png not 1000x200: $IDENT"

audiowaveform -q -i "$OUT/voice.wav" -o "$OUT/peaks.json" \
  --output-format json -b 8 --pixels-per-second 100 || fail "audiowaveform json"
python3 - "$OUT/peaks.json" "$TOT" <<'EOF' || fail "peaks.json assertion"
import json, sys
p = json.load(open(sys.argv[1])); dur = float(sys.argv[2])
data, length, chans = p["data"], p["length"], p.get("channels", 1)
assert len(data) > 0, "peaks data empty"
assert len(data) == length * chans * 2, f"data {len(data)} != length*channels*2 {length*chans*2}"
# length ~= duration*pps (samples_per_pixel = floor(rate/pps), never exact) — 2% tolerance
exp = dur * 100
assert abs(length - exp) / exp <= 0.02, f"length {length} vs duration*pps {exp:.1f}"
assert min(data) < 0 < max(data), "peaks not signed/bipolar"
print(f"peaks ok: length={length} data={len(data)} min={min(data)} max={max(data)}")
EOF

echo "PROOF: T09 packaging — mp3 CHAP x3 within 200ms of ($B2/$B3/$TOT s), m4b 3 aac chapters exact, waveform.png 1000x200 + peaks.json consistent"
exit 0
