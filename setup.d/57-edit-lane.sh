#!/bin/bash
# 57-edit-lane.sh — $0 AI-edit lane: pre-cache timbrooks/instruct-pix2pix
# (fp16 variant, ~2.0GB) into the HF cache so bin/edit-image.sh and gauntlet
# T09 work offline. Idempotent: skips when the cache is present and sane.
# Requires .venv-torch (55-audio-torch.sh) with diffusers>=0.39.
set -u
AUDIO="${AUDIO:-$HOME/sensory-engine/audio}"
VENV_TORCH="${VENV_TORCH:-$AUDIO/.venv-torch}"
PY="$VENV_TORCH/bin/python"
HFHUB="$HOME/.cache/huggingface/hub"
CACHE="$HFHUB/models--timbrooks--instruct-pix2pix"
MIN_MB=1500   # fp16 variant weighs ~2.0GB on disk

[ -x "$PY" ] || { echo "SKIP: .venv-torch missing (run 55-audio-torch.sh first)"; exit 0; }

# diffusers >=0.39 required (0.29 is import-broken against transformers 5.14)
if ! "$PY" -c 'import diffusers,sys; sys.exit(0 if tuple(map(int,diffusers.__version__.split(".")[:2]))>=(0,39) else 1)' 2>/dev/null; then
  echo "upgrading diffusers to 0.39.x"
  "$VENV_TORCH/bin/pip" install -q -U 'diffusers>=0.39,<0.40' || { echo "FAIL: diffusers upgrade"; exit 1; }
fi

# --- pre-cache check: dir present with sane size => done, no network ---
if [ -d "$CACHE" ]; then
  mb=$(du -sm "$CACHE" 2>/dev/null | cut -f1)
  if [ "${mb:-0}" -ge "$MIN_MB" ]; then
    echo "OK: instruct-pix2pix cached (${mb}MB)"
    exit 0
  fi
  echo "cache present but small (${mb}MB < ${MIN_MB}MB) — re-fetching missing files"
fi

# python https doctrine: certifi CA wiring
export SSL_CERT_FILE="$("$PY" -c 'import certifi; print(certifi.where())')"
echo "pre-caching timbrooks/instruct-pix2pix fp16 (~2.0GB)"
"$PY" - <<'PY' || { echo "FAIL: instruct-pix2pix pre-cache"; exit 1; }
from diffusers import StableDiffusionInstructPix2PixPipeline
StableDiffusionInstructPix2PixPipeline.download(
    "timbrooks/instruct-pix2pix", variant="fp16", safety_checker=None)
print("downloaded")
PY

mb=$(du -sm "$CACHE" 2>/dev/null | cut -f1)
[ "${mb:-0}" -ge "$MIN_MB" ] || { echo "FAIL: cache size ${mb:-0}MB < ${MIN_MB}MB"; exit 1; }
echo "OK: instruct-pix2pix cached (${mb}MB)"
exit 0
