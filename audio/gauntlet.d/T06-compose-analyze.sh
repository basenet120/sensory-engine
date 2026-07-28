#!/bin/bash
# T06-compose-analyze — compose fresh MIDI (mido) -> fluidsynth -> essentia/aubio.
# Composes a NEW 120 BPM C-major monophonic 8-note melody in-module (does not
# reuse $AUDIO_TEST/midi-cmajor.mid), renders with fluidsynth + $SOUNDFONT,
# trims the fluidsynth pad (renders past MIDI length), then asserts:
#   - essentia RhythmExtractor2013(multifeature) BPM in [118,122], accepting the
#     half/double tempo octave with the correction documented in the PROOF;
#   - essentia KeyExtractor => C major;
#   - aubioonset count within +/-2 of 8.
set -uo pipefail
. "$HOME/sensory-engine/audio/bin/env.sh"
OUT="${1:?usage: T06-compose-analyze.sh <outdir>}"
mkdir -p "$OUT"
cd "$OUT" || exit 1

# --- compose: 8 half-notes C4..C5 (C-major scale), 120 BPM, 480 TPB => 8.0 s ---
"$VENV_AUDIO/bin/python" - <<'EOF' || exit 2
from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo
TPB = 480
mid = MidiFile(ticks_per_beat=TPB)
tr = MidiTrack(); mid.tracks.append(tr)
tr.append(MetaMessage("set_tempo", tempo=bpm2tempo(120), time=0))
tr.append(MetaMessage("time_signature", numerator=4, denominator=4, time=0))
tr.append(Message("program_change", program=0, time=0))     # acoustic grand
for n in (60, 62, 64, 65, 67, 69, 71, 72):                   # C-major scale
    tr.append(Message("note_on",  note=n, velocity=90, time=0))
    tr.append(Message("note_off", note=n, velocity=0, time=2*TPB))  # half note = 1.0 s
mid.save("melody.mid")
print("composed melody.mid: 8 half-notes C4..C5 @120BPM")
EOF

# --- render + trim the fluidsynth pad: nominal = 8 notes * 1.0 s = 8.0 s ---
fluidsynth -ni -F raw.wav "$SOUNDFONT" melody.mid >/dev/null 2>&1 || exit 3
DUR=8.0
ffmpeg -hide_banner -loglevel error -y -i raw.wav -t $DUR -ac 1 render.wav || exit 3
"$AUDIO/bin/verify_audio.sh" render.wav 7 || exit 3

# --- human-checkable spectrogram (8 ascending note bands should be visible) ---
SPEC="$OUT/T06-melody-spectrogram.png"
sox render.wav -n spectrogram -o "$SPEC" -x 1024 -y 513 -z 90 || exit 3
[ -s "$SPEC" ] || { echo "FAIL: spectrogram PNG missing/empty"; exit 3; }

# --- essentia: tempo + key (import spams warnings -> stderr silenced) ---
ESS=$("$VENV_AUDIO/bin/python" - 2>/dev/null <<'EOF'
import sys
import essentia.standard as es
audio = es.MonoLoader(filename="render.wav", sampleRate=44100)()
bpm, beats, conf, _, _ = es.RhythmExtractor2013(method="multifeature")(audio)
key, scale, strength = es.KeyExtractor()(audio)
corrected = bpm; note = "as-is"
if not (118 <= bpm <= 122):
    for mult, tag in ((2.0, "x2 half-octave"), (0.5, "x0.5 double-octave")):
        if 118 <= bpm*mult <= 122:
            corrected = bpm*mult; note = tag; break
ok_bpm = 118 <= corrected <= 122
ok_key = (key == "C" and scale == "major")
print(f"bpm={bpm:.2f} corrected={corrected:.2f}({note}) conf={conf:.2f} "
      f"key={key} {scale} strength={strength:.2f}")
sys.exit(0 if (ok_bpm and ok_key) else 1)
EOF
) || { echo "FAIL: essentia assertion (want BPM 118-122 incl. octave fix, C major): $ESS"; exit 4; }

# --- aubioonset: count within +/-2 of 8 (t=0.0 leading onset is normal) ---
ONSETS=$(aubioonset render.wav 2>/dev/null | wc -l | tr -d ' ')
python3 -c "import sys; sys.exit(0 if abs(int('$ONSETS')-8)<=2 else 1)" \
  || { echo "FAIL: aubioonset count $ONSETS not within 8+/-2"; exit 5; }

echo "PROOF: T06 fresh mido melody -> fluidsynth: essentia $ESS; aubioonset count=$ONSETS (target 8+/-2); spectrogram=$SPEC"
exit 0
