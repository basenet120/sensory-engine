#!/bin/bash
# 55-audio-torch.sh — heavy ML audio stack in its own venv ($VENV_TORCH).
# Idempotent: venv-if-missing, per-package import checks, model-cache checks.
# All wheels come from PLAIN PyPI: macOS arm64 torch wheels are CPU+MPS builds;
# the Linux "use the cpu index to avoid cudart" rule does NOT apply on macOS.
set -u
AUDIO="${AUDIO:-$HOME/sensory-engine/audio}"
VENV_TORCH="${VENV_TORCH:-$AUDIO/.venv-torch}"
PYFW=/Library/Frameworks/Python.framework/Versions/3.14/bin/python3
HFHUB="$HOME/.cache/huggingface/hub"
fail=0

# --- venv ---
if [ ! -x "$VENV_TORCH/bin/python" ]; then
  "$PYFW" -m venv "$VENV_TORCH" || { echo "FAIL: venv create"; exit 1; }
  "$VENV_TORCH/bin/pip" install -q --upgrade pip
fi
PY="$VENV_TORCH/bin/python"

# --- per-package: import-check before install, SEPARATE pip invocations ---
need() { "$PY" -c "import $1" >/dev/null 2>&1; }
inst() { # inst <import_name> <pip_spec...>
  local mod="$1"; shift
  if ! need "$mod"; then
    echo "installing: $*"
    "$VENV_TORCH/bin/pip" install -q "$@" || { echo "FAIL: pip install $*"; fail=1; return 1; }
    need "$mod" || { echo "FAIL: import $mod after install"; fail=1; return 1; }
  fi
}
inst torch 'torch>=2.13,<2.14'
inst torchaudio torchaudio
inst numpy numpy            # demucs 4.1.0 does NOT declare numpy; needed at runtime
inst demucs demucs
inst pyannote.audio pyannote.audio
inst panns_inference panns-inference
inst scipy scipy
# transformers: chatterbox-tts pins ==5.2.0 which BREAKS MusicGen loading; we
# require >=5.14 here (musicgen lane). chatterbox lives in its own venv below.
if ! "$PY" -c 'import transformers,sys; sys.exit(0 if tuple(map(int,transformers.__version__.split(".")[:2]))>=(5,14) else 1)' 2>/dev/null; then
  "$VENV_TORCH/bin/pip" install -q 'transformers>=5.14' || { echo "FAIL: transformers"; fail=1; }
fi

# --- PANNs assets (~/panns_data; panns_inference shells out to wget which macOS lacks) ---
PD="$HOME/panns_data"
mkdir -p "$PD"
if [ ! -s "$PD/class_labels_indices.csv" ]; then
  curl -sL -o "$PD/class_labels_indices.csv" \
    "http://storage.googleapis.com/us_audioset/youtube_corpus/v1/csv/class_labels_indices.csv" || fail=1
fi
CKPT="$PD/Cnn14_mAP=0.431.pth"
if [ ! -f "$CKPT" ] || [ "$(stat -f%z "$CKPT" 2>/dev/null || echo 0)" -lt 300000000 ]; then
  echo "downloading PANNs Cnn14 checkpoint (312MB)"
  curl -sL -o "$CKPT" "https://zenodo.org/record/3987831/files/Cnn14_mAP%3D0.431.pth?download=1" || fail=1
fi
[ "$(stat -f%z "$CKPT" 2>/dev/null || echo 0)" -ge 300000000 ] || { echo "FAIL: panns checkpoint size"; fail=1; }

# --- model cache prewarm checks (presence + size sanity; no re-downloads) ---
cache_ok() { # cache_ok <dir> <min_mb>
  local d="$HFHUB/$1" mb
  [ -d "$d" ] || return 1
  mb=$(du -sm "$d" 2>/dev/null | cut -f1)
  [ "${mb:-0}" -ge "$2" ]
}
if ! cache_ok models--adefossez--HTDemucs 80; then
  echo "prewarming demucs htdemucs (~320MB)"
  ffmpeg -y -v error -f lavfi -t 8 -i "sine=frequency=220:sample_rate=44100" /tmp/demucs-prewarm.wav && \
  "$PY" -m demucs -d cpu --two-stems=vocals -o /tmp/demucs-prewarm /tmp/demucs-prewarm.wav >/dev/null 2>&1 || { echo "FAIL: demucs prewarm"; fail=1; }
fi
if ! cache_ok models--pyannote-community--speaker-diarization-community-1 20; then
  echo "prewarming pyannote community diarization (ungated, no token)"
  "$PY" -c 'from pyannote.audio import Pipeline; Pipeline.from_pretrained("pyannote-community/speaker-diarization-community-1")' || { echo "FAIL: pyannote prewarm"; fail=1; }
fi
if ! cache_ok models--facebook--musicgen-small 2000; then
  echo "prewarming facebook/musicgen-small (~2.2GB; CC-BY-NC-4.0)"
  "$PY" -c 'from transformers import AutoProcessor, MusicgenForConditionalGeneration as M; AutoProcessor.from_pretrained("facebook/musicgen-small"); M.from_pretrained("facebook/musicgen-small")' || { echo "FAIL: musicgen prewarm"; fail=1; }
fi

# --- chatterbox: separate uv venv (transformers==5.2.0 pin conflicts with musicgen) ---
VENV_CBX="$AUDIO/.venv-chatterbox"
if command -v uv >/dev/null 2>&1; then
  if ! "$VENV_CBX/bin/python" -c 'from chatterbox.tts_turbo import ChatterboxTurboTTS; import perth; assert perth.PerthImplicitWatermarker' >/dev/null 2>&1; then
    uv venv "$VENV_CBX" --python 3.13 >/dev/null 2>&1 || true
    # numba constraint: uv otherwise resolves numba 0.53/llvmlite 0.36 (no arm64 wheels).
    # setuptools<81: perth watermarker needs pkg_resources or it silently becomes None.
    uv pip install --python "$VENV_CBX/bin/python" -q chatterbox-tts 'numba>=0.61' 'llvmlite>=0.44' 'setuptools<81' || echo "WARN: chatterbox install failed (stretch; cloning routes to XTTS-v2)"
    "$VENV_CBX/bin/python" -c 'from chatterbox.tts_turbo import ChatterboxTurboTTS; import perth; assert perth.PerthImplicitWatermarker' >/dev/null 2>&1 || echo "WARN: chatterbox import/watermarker failed"
  fi
  cache_ok models--ResembleAI--chatterbox-turbo 1500 || echo "NOTE: chatterbox-turbo weights not cached (~2GB, downloads on first synth)"
else
  echo "WARN: uv not installed; skipping chatterbox venv"
fi

[ "$fail" -eq 0 ] && echo "OK: 55-audio-torch healthy" || echo "DEGRADED: see FAIL lines above"
exit $fail
