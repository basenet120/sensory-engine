#!/bin/bash
# 40-models.sh — pre-warm ML models so downloads never happen mid-task (idempotent).
# rembg u2net (~176MB -> ~/.u2net) and faster-whisper tiny (-> HF cache).
set -u
ENGINE="$HOME/sensory-engine"
VENV="$ENGINE/.venv"
PYV="$VENV/bin/python"
[ -x "$PYV" ] || { echo "[40-models] venv missing — run 20-python.sh first"; exit 1; }

# --- rembg u2net ---
U2NET="$HOME/.u2net/u2net.onnx"
if [ -f "$U2NET" ] && [ "$(stat -f%z "$U2NET")" -gt 170000000 ]; then
  echo "[40-models] u2net already cached"
else
  echo "[40-models] warming rembg (downloads ~176MB u2net)"
  if command -v magick >/dev/null 2>&1; then
    magick -size 64x64 gradient: /tmp/rembg-warm.png
  else
    "$PYV" -c "from PIL import Image; Image.new('RGB',(64,64),(128,128,128)).save('/tmp/rembg-warm.png')"
  fi
  "$VENV/bin/rembg" i /tmp/rembg-warm.png /tmp/rembg-warm-out.png || exit 1
  [ -s /tmp/rembg-warm-out.png ] || { echo "[40-models] rembg output missing"; exit 1; }
fi

# --- faster-whisper tiny (int8) ---
# Cached under HF hub cache as models--Systran--faster-whisper-tiny
FW_CACHE=$(ls -d "${HF_HOME:-$HOME/.cache/huggingface}/hub/models--Systran--faster-whisper-tiny" 2>/dev/null || true)
if [ -n "$FW_CACHE" ]; then
  echo "[40-models] faster-whisper tiny already cached"
else
  echo "[40-models] warming faster-whisper tiny"
  say -o /tmp/fw-warm.aiff "sensory engine warm up" || exit 1
  # NOTE: brew ffmpeg may be broken (libjxl dylib skew); afconvert is built-in and reliable.
  afconvert -f WAVE -d LEI16@16000 -c 1 /tmp/fw-warm.aiff /tmp/fw-warm.wav || exit 1
  "$PYV" - <<'PYEOF' || exit 1
from faster_whisper import WhisperModel
m = WhisperModel("tiny", compute_type="int8")
segs, _ = m.transcribe("/tmp/fw-warm.wav")
text = " ".join(s.text for s in segs).lower()
assert "sensory" in text or "engine" in text, f"bad transcript: {text}"
print("transcript ok:", text)
PYEOF
fi

echo "[40-models] OK"
exit 0
