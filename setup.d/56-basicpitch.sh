#!/bin/bash
# 56-basicpitch.sh — basic-pitch polyphonic audio->MIDI sidecar venv.
# basic-pitch has no Python 3.14 path; on Python 3.11 (uv-managed) it installs
# clean on macOS arm64 (CoreML backend via coremltools — tf-macos not needed
# at <=3.11). setuptools<81 required (pkg_resources removal breaks deps).
# Idempotent: venv-if-missing, functional import check before any install.
set -u
AUDIO="${AUDIO:-$HOME/sensory-engine/audio}"
VENV_BP="$AUDIO/.venv-basicpitch"
UV="$(command -v uv || echo /opt/homebrew/bin/uv)"

ok() {
  "$VENV_BP/bin/python" -c \
    "import basic_pitch; from basic_pitch import ICASSP_2022_MODEL_PATH" \
    >/dev/null 2>&1
}

if [ -x "$VENV_BP/bin/python" ] && ok; then
  echo "basic-pitch sidecar OK ($("$VENV_BP/bin/python" -V 2>&1))"
  exit 0
fi

[ -x "$UV" ] || { echo "FAIL: uv not found"; exit 1; }

if [ ! -x "$VENV_BP/bin/python" ]; then
  "$UV" venv --python 3.11 "$VENV_BP" || { echo "FAIL: uv venv 3.11"; exit 1; }
fi

"$UV" pip install --python "$VENV_BP/bin/python" -q \
  basic-pitch "setuptools<81" || { echo "FAIL: uv pip install basic-pitch"; exit 1; }

ok || { echo "FAIL: basic_pitch import check"; exit 1; }
echo "basic-pitch sidecar installed ($("$VENV_BP/bin/python" -V 2>&1))"
