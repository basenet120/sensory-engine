#!/bin/bash
# verify_audio.sh <file> [min_duration_s]
# The no-playback verification gate: run after EVERY audio generation step.
# Asserts: file exists & non-empty, ffprobe decodes it, duration > min (default
# 0.2s), and astats RMS proves it is not digital silence (RMS > -80 dBFS).
# Prints one PROOF line; exit 0 = healthy, 1 = failed (reason on stderr).
set -uo pipefail
F="${1:?usage: verify_audio.sh <file> [min_duration_s]}"
MIN="${2:-0.2}"

[ -s "$F" ] || { echo "verify_audio: missing/empty: $F" >&2; exit 1; }

DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$F" 2>/dev/null)
[ -n "$DUR" ] || { echo "verify_audio: ffprobe cannot decode: $F" >&2; exit 1; }
python3 -c "import sys; sys.exit(0 if float('$DUR') > float('$MIN') else 1)" \
  || { echo "verify_audio: duration $DUR <= $MIN s: $F" >&2; exit 1; }

# Overall RMS level from astats; -inf or < -80 dBFS == effectively silent.
RMS=$(ffmpeg -hide_banner -i "$F" -map 0:a:0 -af astats=measure_perchannel=none -f null - 2>&1 \
      | awk '/Overall/{o=1} o && /RMS level dB/{print $NF; exit}')
[ -n "$RMS" ] || { echo "verify_audio: no astats RMS (no audio stream?): $F" >&2; exit 1; }
python3 -c "
import sys
r = '$RMS'
sys.exit(1 if r in ('-inf','nan') else (0 if float(r) > -80.0 else 1))" \
  || { echo "verify_audio: digital silence (RMS $RMS dB): $F" >&2; exit 1; }

echo "PROOF: audio-ok $F dur=${DUR}s rms=${RMS}dB"
