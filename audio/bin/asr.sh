#!/bin/bash
# asr.sh <media-file> [outbase] — universal hearing entrypoint.
# Accepts ANY audio or video file ffmpeg can decode. Normalizes to the ASR
# canon (16 kHz mono s16 wav) then transcribes with faster-whisper
# (base / int8 / VAD). Why 16 kHz mono: Whisper models are trained on 16 kHz
# mono — anything higher is resampled internally anyway, so pre-converting
# cuts decode time and shrinks any API-upload payload ~6x vs 48 kHz stereo
# with zero accuracy cost.
#
# Outputs: outbase.txt (plain text), outbase.srt, outbase.vtt,
#          outbase.json (segments with start/end timestamps).
# Prints:  language, audio duration, wall time, realtime factor.
# vad_filter=True is mandatory: it prevents Whisper hallucinating words on
# music/tones/silence (proven: 30 s pure sine -> 0 words).
set -euo pipefail
IN="${1:?usage: asr.sh <media-file> [outbase]}"
OUTBASE="${2:-${IN%.*}}"
[ -s "$IN" ] || { echo "asr.sh: missing/empty input: $IN" >&2; exit 1; }

AUDIO="${AUDIO:-$HOME/sensory-engine/audio}"
VENV_AUDIO="${VENV_AUDIO:-$AUDIO/.venv-audio}"
ASR_RATE="${ASR_RATE:-16000}"

TMPWAV=$(mktemp -t asr).wav
trap 'rm -f "$TMPWAV"' EXIT

# -vn drops any video stream (video files ride through the same path).
ffmpeg -hide_banner -loglevel error -y -i "$IN" -vn \
  -ac 1 -ar "$ASR_RATE" -sample_fmt s16 "$TMPWAV"

"$VENV_AUDIO/bin/python" - "$TMPWAV" "$OUTBASE" <<'PY'
import json, sys, time
from faster_whisper import WhisperModel

wav, outbase = sys.argv[1], sys.argv[2]
model = WhisperModel("base", device="cpu", compute_type="int8")
t0 = time.time()
# transcribe() returns a LAZY generator — list() it or nothing runs.
segments, info = model.transcribe(wav, vad_filter=True)
segments = list(segments)
wall = time.time() - t0

def ts(sec, sep):
    h = int(sec // 3600); m = int(sec % 3600 // 60); s = sec % 60
    return f"{h:02d}:{m:02d}:{s:06.3f}".replace(".", sep)

txt = "\n".join(s.text.strip() for s in segments)
open(outbase + ".txt", "w").write(txt + ("\n" if txt else ""))

with open(outbase + ".srt", "w") as f:
    for i, s in enumerate(segments, 1):
        f.write(f"{i}\n{ts(s.start, ',')} --> {ts(s.end, ',')}\n{s.text.strip()}\n\n")

with open(outbase + ".vtt", "w") as f:
    f.write("WEBVTT\n\n")
    for s in segments:
        f.write(f"{ts(s.start, '.')} --> {ts(s.end, '.')}\n{s.text.strip()}\n\n")

json.dump(
    {"language": info.language, "language_probability": round(info.language_probability, 3),
     "duration": round(info.duration, 3),
     "segments": [{"start": round(s.start, 3), "end": round(s.end, 3), "text": s.text.strip()}
                  for s in segments]},
    open(outbase + ".json", "w"), indent=1)

rtf = wall / info.duration if info.duration else 0
print(f"language={info.language} (p={info.language_probability:.2f}) "
      f"duration={info.duration:.2f}s wall={wall:.2f}s rtf={rtf:.2f}x "
      f"segments={len(segments)} words={len(txt.split())}")
PY
echo "asr.sh: wrote $OUTBASE.{txt,srt,vtt,json}"
