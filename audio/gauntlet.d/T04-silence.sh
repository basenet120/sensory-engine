#!/bin/bash
# T04-silence — silencedetect gap localization + silenceremove gap compression.
# Usage: bash T04-silence.sh <outdir>
set -uo pipefail
OUT="${1:?usage: bash T04-silence.sh <outdir>}"
mkdir -p "$OUT"
source "$HOME/sensory-engine/audio/bin/env.sh"

FIX="$OUT/t04-tone-sil-tone.wav"
TRIM="$OUT/t04-trimmed.wav"

# Fixture per master-silence.md: tone(3s) + silence(2s) + tone(3s).
# anullsrc has no duration option — atrim it. volume=-6dB for headroom.
ffmpeg -hide_banner -y -filter_complex "\
sine=f=440:d=3:r=48000[a];\
anullsrc=r=48000:cl=mono,atrim=0:2[s];\
sine=f=440:d=3:r=48000[b];\
[a][s][b]concat=n=3:v=0:a=1,volume=-6dB[out]" \
  -map "[out]" -c:a pcm_s16le "$FIX" 2>"$OUT/t04-gen.log" \
  || { echo "FAIL: fixture generation"; exit 2; }
"$AUDIO/bin/verify_audio.sh" "$FIX" 7 || { echo "FAIL: verify_audio on fixture"; exit 3; }
# --pixels-per-second 100 so the full 8 s fits in 900 px (default zoom shows ~4.8 s)
audiowaveform -i "$FIX" -o "$OUT/t04-fixture-waveform.png" -w 900 -h 200 \
  --pixels-per-second 100 --amplitude-scale auto >/dev/null 2>&1 || true

# --- Detect (timestamps on stderr)
ffmpeg -hide_banner -i "$FIX" -af silencedetect=noise=-35dB:d=0.4 -f null - 2>&1 \
  | grep silencedetect > "$OUT/t04-detect.txt"
SSTART=$(awk -F'silence_start: ' '/silence_start/{print $2; exit}' "$OUT/t04-detect.txt" | awk '{print $1}')
SEND=$(awk -F'silence_end: ' '/silence_end/{print $2; exit}' "$OUT/t04-detect.txt" | awk '{print $1}')
[ -n "$SSTART" ] && [ -n "$SEND" ] || { echo "FAIL: silencedetect reported no silence"; exit 4; }

python3 -c "
s, e = float('$SSTART'), float('$SEND')
assert abs(s - 3.0) <= 0.3, f'FAIL: silence_start {s} not within 3.0 +/- 0.3'
assert abs(e - 5.0) <= 0.3, f'FAIL: silence_end {e} not within 5.0 +/- 0.3'
" || { echo "FAIL: detected silence_start=$SSTART silence_end=$SEND (want 3.0/5.0 +/- 0.3)"; exit 5; }

# --- Remove (recipe params). stop_periods=-1 KEEPS stop_duration=0.5 per gap,
# so expected output = 6 s of tone + 0.5 s kept gap = 6.5 s.
ffmpeg -hide_banner -y -i "$FIX" -af \
  "silenceremove=start_periods=1:start_threshold=-35dB:stop_periods=-1:stop_threshold=-35dB:stop_duration=0.5" \
  "$TRIM" 2>"$OUT/t04-remove.log" || { echo "FAIL: silenceremove"; exit 6; }
"$AUDIO/bin/verify_audio.sh" "$TRIM" 5 || { echo "FAIL: verify_audio on trimmed output"; exit 7; }
audiowaveform -i "$TRIM" -o "$OUT/t04-trimmed-waveform.png" -w 900 -h 200 \
  --pixels-per-second 100 --amplitude-scale auto >/dev/null 2>&1 || true

DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$TRIM")
python3 -c "
d = float('$DUR')
assert abs(d - 6.5) <= 0.4, f'FAIL: trimmed duration {d} not within 6.5 +/- 0.4'
" || { echo "FAIL: trimmed duration $DUR s (want 6.5 +/- 0.4)"; exit 8; }

echo "PROOF: silencedetect start=${SSTART}s end=${SEND}s (true 3.0/5.0); silenceremove kept 0.5s gap -> dur=${DUR}s (want 6.5 +/- 0.4) ($TRIM)"
exit 0
