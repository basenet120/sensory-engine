#!/bin/bash
# T01-speak-hear — piper TTS round-trip through faster-whisper ASR.
# Usage: bash T01-speak-hear.sh <outdir>
set -uo pipefail
OUT="${1:?usage: bash T01-speak-hear.sh <outdir>}"
mkdir -p "$OUT"
source "$HOME/sensory-engine/audio/bin/env.sh"

WAV="$OUT/t01-sentence.wav"

# Fixed sentence: 12 distinct concrete content words (stems checked below).
SENTENCE="The purple elephant painted seven wooden bicycles near the frozen river while monkeys carried yellow umbrellas."

echo "$SENTENCE" | piper \
  -m "$AUDIO/assets/models/piper/en_US-lessac-medium.onnx" \
  -f "$WAV" || { echo "FAIL: piper render failed"; exit 2; }

"$AUDIO/bin/verify_audio.sh" "$WAV" 2 || { echo "FAIL: verify_audio on piper render"; exit 3; }

# Human-checkable waveform PNG
# --pixels-per-second sized so the WHOLE clip fits (default zoom shows only ~4.8 s)
audiowaveform -i "$WAV" -o "$OUT/t01-waveform.png" -w 900 -h 200 \
  --pixels-per-second 120 --amplitude-scale auto >/dev/null 2>&1 || true

# ASR: faster-whisper base/int8, VAD on, materialize the lazy generator.
"$VENV_AUDIO/bin/python" - "$WAV" "$OUT" <<'PY'
import sys
wav, out = sys.argv[1], sys.argv[2]
from faster_whisper import WhisperModel
model = WhisperModel("base", device="cpu", compute_type="int8")
segments, info = model.transcribe(wav, vad_filter=True)
segments = list(segments)  # LAZY GENERATOR — materialize
text = " ".join(s.text for s in segments).lower()
open(f"{out}/t01-transcript.txt", "w").write(text + "\n")
# 12 content-word stems (stems so plural/singular drift still matches)
stems = ["purple","elephant","painted","seven","wooden","bicycle",
         "frozen","river","monkey","carried","yellow","umbrella"]
hits = [w for w in stems if w in text]
missing = [w for w in stems if w not in text]
print(f"lang={info.language} p={info.language_probability:.2f} recovered={len(hits)}/12 missing={missing}")
assert info.language == "en", f"FAIL: detected language {info.language} != en"
assert len(hits) >= 10, f"FAIL: only {len(hits)}/12 content words recovered; missing {missing}; transcript: {text}"
print(f"T01OK {len(hits)} {info.language}")
PY
RC=$?
[ $RC -eq 0 ] || { echo "FAIL: ASR round-trip assertion failed (rc=$RC)"; exit 4; }

N=$("$VENV_AUDIO/bin/python" -c "
t=open('$OUT/t01-transcript.txt').read().lower()
stems=['purple','elephant','painted','seven','wooden','bicycle','frozen','river','monkey','carried','yellow','umbrella']
print(sum(1 for w in stems if w in t))")
echo "PROOF: piper->faster-whisper round-trip recovered ${N}/12 content words, language=en ($WAV)"
exit 0
