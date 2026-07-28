#!/bin/bash
# T07-stems — demucs two-stem separation pulls the voice out of a music mix.
# Fixture (synthesized fresh each run): the T01 12-word piper sentence mixed with
# a fluidsynth music bed (make-music.py chill, 8 bars @100 BPM = 19.2 s) at
# comparable RMS, ~20 s total. Asserts: demucs CPU wall < 180 s; faster-whisper
# recovers >=8/12 content words from vocals.wav and <=2/12 from no_vocals.wav;
# verify_audio passes on both stems.
set -uo pipefail
. "$HOME/sensory-engine/audio/bin/env.sh"
OUT="${1:?usage: T07-stems.sh <outdir>}"
mkdir -p "$OUT"
cd "$OUT" || exit 1

SENTENCE="The purple elephant painted seven wooden bicycles near the frozen river while monkeys carried yellow umbrellas."

# --- speech (piper, 22050 mono) ---
echo "$SENTENCE" | piper \
  -m "$AUDIO/assets/models/piper/en_US-lessac-medium.onnx" \
  -f speech.wav || { echo "FAIL: piper render"; exit 2; }
"$AUDIO/bin/verify_audio.sh" speech.wav 3 || exit 2

# --- music bed (fresh composition -> fluidsynth; trim the fluidsynth pad) ---
"$VENV_AUDIO/bin/python" "$AUDIO/bin/make-music.py" bed.mid --bpm 100 --bars 8 --style chill \
  || { echo "FAIL: make-music.py"; exit 3; }
fluidsynth -ni -F bed-raw.wav "$SOUNDFONT" bed.mid >/dev/null 2>&1 || exit 3
ffmpeg -hide_banner -loglevel error -y -i bed-raw.wav -t 19.2 bed.wav || exit 3
"$AUDIO/bin/verify_audio.sh" bed.wav 15 || exit 3

# --- level-match: bring the bed's RMS up to the speech RMS ("comparable level") ---
# astats on mono has NO Overall section — take the channel 'RMS level dB' directly.
rms() { ffmpeg -hide_banner -i "$1" -af astats -f null - 2>&1 | awk '/RMS level dB/{print $NF; exit}'; }
SP_RMS=$(rms speech.wav); BED_RMS=$(rms bed.wav)
GAIN=$(python3 -c "print(f'{float('$SP_RMS')-float('$BED_RMS'):.2f}')")

# --- mix: speech starts at 1 s, padded to 20 s; amix normalize=0 keeps levels ---
ffmpeg -hide_banner -loglevel error -y -i speech.wav -i bed.wav -filter_complex "\
[0:a]aresample=44100,adelay=1000:all=1,apad=whole_dur=20[sp];\
[1:a]aresample=44100,volume=${GAIN}dB,apad=whole_dur=20[bed];\
[sp][bed]amix=inputs=2:duration=first:normalize=0[out]" \
  -map "[out]" -ac 2 -ar 44100 -c:a pcm_s16le mix.wav || exit 4
"$AUDIO/bin/verify_audio.sh" mix.wav 19 || exit 4
sox mix.wav -n spectrogram -o "$OUT/T07-mix-spectrogram.png" -x 1024 -y 513 -z 90 || true

# --- demucs two-stems, CPU, timed ---
T0=$SECONDS
"$VENV_TORCH/bin/python" -m demucs -d cpu --two-stems=vocals -o sep mix.wav \
  >demucs.log 2>&1 || { echo "FAIL: demucs (see demucs.log)"; tail -5 demucs.log; exit 5; }
WALL=$((SECONDS-T0))
[ "$WALL" -lt 180 ] || { echo "FAIL: demucs wall ${WALL}s >= 180s"; exit 5; }

VOC="sep/htdemucs/mix/vocals.wav"
NOV="sep/htdemucs/mix/no_vocals.wav"
"$AUDIO/bin/verify_audio.sh" "$VOC" 15 || { echo "FAIL: verify_audio vocals stem"; exit 6; }
"$AUDIO/bin/verify_audio.sh" "$NOV" 15 || { echo "FAIL: verify_audio no_vocals stem"; exit 6; }

# --- ASR word recovery on each stem ---
RES=$("$VENV_AUDIO/bin/python" - "$VOC" "$NOV" 2>/dev/null <<'EOF'
import sys
from faster_whisper import WhisperModel
stems = ["purple","elephant","painted","seven","wooden","bicycle",
         "frozen","river","monkey","carried","yellow","umbrella"]
model = WhisperModel("base", device="cpu", compute_type="int8")
def words(path):
    segs, _ = model.transcribe(path, vad_filter=True)
    text = " ".join(s.text for s in list(segs)).lower()   # LAZY generator — list()
    return sum(1 for w in stems if w in text)
v, n = words(sys.argv[1]), words(sys.argv[2])
print(f"vocals={v}/12 no_vocals={n}/12")
sys.exit(0 if (v >= 8 and n <= 2) else 1)
EOF
) || { echo "FAIL: stem ASR assertion (want vocals>=8, no_vocals<=2): $RES"; exit 7; }

echo "PROOF: T07 demucs two-stems in ${WALL}s (<180s); word recovery $RES; both stems verify_audio-clean; spectrogram=$OUT/T07-mix-spectrogram.png"
exit 0
