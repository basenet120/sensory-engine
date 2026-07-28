#!/bin/bash
# T03-ducking — sidechain-ducked voice-over-music mix with honest depth control.
# Usage: bash T03-ducking.sh <outdir>
set -uo pipefail
OUT="${1:?usage: bash T03-ducking.sh <outdir>}"
mkdir -p "$OUT"
source "$HOME/sensory-engine/audio/bin/env.sh"

MID="$OUT/t03-bed.mid"
RAW="$OUT/t03-bed-raw.wav"
BED="$OUT/t03-music20.wav"
VOICE="$OUT/t03-voice.wav"
MIX="$OUT/t03-mix.wav"
TAP="$OUT/t03-duck-music-only.wav"

# --- Music bed: mido MIDI (sustained string chords, no decay gaps) -> fluidsynth
"$VENV_AUDIO/bin/python" - "$MID" <<'PY'
import sys, mido
mid = mido.MidiFile(ticks_per_beat=480)
tr = mido.MidiTrack(); mid.tracks.append(tr)
tr.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(120), time=0))
tr.append(mido.MetaMessage('time_signature', numerator=4, denominator=4, time=0))
tr.append(mido.Message('program_change', program=48, time=0))  # GM strings: sustained bed
chords = [[48,55,60,64],[45,52,57,60],[41,48,53,57],[43,50,55,59]]
# 120 BPM -> 1 bar = 2 s; 11 bars = 22 s of MIDI, trimmed to 20 s after render
for i in range(11):
    ch = chords[i % 4]
    for n in ch:
        tr.append(mido.Message('note_on', note=n, velocity=80, time=0))
    first = True
    for n in ch:
        tr.append(mido.Message('note_off', note=n, velocity=0, time=1920 if first else 0))
        first = False
mid.save(sys.argv[1])
PY
[ -s "$MID" ] || { echo "FAIL: mido MIDI generation"; exit 2; }

fluidsynth -ni -F "$RAW" -r 48000 "$SOUNDFONT" "$MID" >/dev/null 2>&1
"$AUDIO/bin/verify_audio.sh" "$RAW" 15 || { echo "FAIL: fluidsynth render"; exit 3; }

# fluidsynth pads past MIDI length — trim to exactly 20 s, then gain to ~-25 dB RMS
# so the duck engages (threshold=0.05 ~ -26 dBFS on the voice key).
RMS_RAW=$(ffmpeg -hide_banner -ss 0 -t 20 -i "$RAW" -af astats=measure_perchannel=none -f null - 2>&1 \
  | awk '/RMS level dB/{print $NF; exit}')
GAIN=$(python3 -c "print(round(-25.0 - float('$RMS_RAW'), 2))")
ffmpeg -hide_banner -y -i "$RAW" -t 20 -af "volume=${GAIN}dB" -ar 48000 "$BED" 2>/dev/null
"$AUDIO/bin/verify_audio.sh" "$BED" 19 || { echo "FAIL: bed trim/gain"; exit 4; }

# --- Voice: ~6 s piper sentence
echo "The lighthouse keeper climbed the spiral staircase every evening to polish the enormous rotating lamp before sunset." \
  | piper -m "$AUDIO/assets/models/piper/en_US-lessac-medium.onnx" -f "$VOICE" \
  || { echo "FAIL: piper voice render"; exit 5; }
"$AUDIO/bin/verify_audio.sh" "$VOICE" 4 || { echo "FAIL: verify_audio on voice"; exit 6; }

# --- Ducking chain (master-ducking.md): apad BOTH voice branches, normalize=0,
# asplit tap of the DUCKED music rendered alone for honest depth measurement.
ffmpeg -hide_banner -y -i "$BED" -i "$VOICE" -filter_complex "\
[1:a]aresample=48000,adelay=5000:all=1,asplit=2[vk][vm];\
[vk]apad[vkp];[vm]apad[vmp];\
[0:a][vkp]sidechaincompress=threshold=0.05:ratio=8:attack=20:release=400[ducko];\
[ducko]asplit=2[duck][ducktap];\
[duck][vmp]amix=inputs=2:duration=first:normalize=0[mix]" \
-map "[mix]" "$MIX" -map "[ducktap]" "$TAP" 2>"$OUT/t03-ffmpeg.log" \
  || { echo "FAIL: ducking filtergraph"; exit 7; }

"$AUDIO/bin/verify_audio.sh" "$MIX" 15 || { echo "FAIL: verify_audio on mix"; exit 8; }
# --pixels-per-second 45 so all 20 s fit in 900 px (default zoom shows only ~4.8 s
# — which is identical in mix and tap since the voice enters at 5 s)
audiowaveform -i "$MIX" -o "$OUT/t03-mix-waveform.png" -w 900 -h 200 \
  --pixels-per-second 45 --amplitude-scale auto >/dev/null 2>&1 || true
audiowaveform -i "$TAP" -o "$OUT/t03-ducktap-waveform.png" -w 900 -h 200 \
  --pixels-per-second 45 --amplitude-scale auto >/dev/null 2>&1 || true

# --- Assert 1: mix duration 20.0 +/- 0.2
DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$MIX")
python3 -c "
d = float('$DUR')
assert abs(d - 20.0) <= 0.2, f'FAIL: mix duration {d} not within 20.0 +/- 0.2'
" || { echo "FAIL: mix duration $DUR s (want 20.0 +/- 0.2)"; exit 9; }

# --- Assert 2: duck depth. Windowed RMS 6-9 s (voice active), ducked tap vs the
# UN-ducked bed at the SAME window (beds with decay make before/after lie).
win_rms() { ffmpeg -hide_banner -ss 6 -t 3 -i "$1" -af astats=measure_perchannel=none -f null - 2>&1 \
  | awk '/RMS level dB/{print $NF; exit}'; }
RMS_DUCK=$(win_rms "$TAP")
RMS_CTRL=$(win_rms "$BED")
[ -n "$RMS_DUCK" ] && [ -n "$RMS_CTRL" ] || { echo "FAIL: windowed astats parse"; exit 10; }
DEPTH=$(python3 -c "
duck, ctrl = float('$RMS_DUCK'), float('$RMS_CTRL')
depth = ctrl - duck
assert depth >= 6.0, f'FAIL: duck depth {depth:.2f} dB < 6 dB (ducked {duck}, un-ducked control {ctrl})'
print(f'{depth:.2f}')
") || { echo "FAIL: duck depth (ducked=$RMS_DUCK, control=$RMS_CTRL @ 6-9s)"; exit 11; }

echo "PROOF: duck mix dur=${DUR}s; 6-9s window ducked=${RMS_DUCK} dB vs un-ducked=${RMS_CTRL} dB => depth ${DEPTH} dB (>=6) ($MIX)"
exit 0
