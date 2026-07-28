#!/bin/bash
# 20-python.sh — Sensory Engine Python organ (idempotent).
# Creates the venv only if missing, installs only missing packages.
# Venv python: python.org 3.14.2 Framework build (all needed arm64 wheels exist on 3.14).
set -u
ENGINE="$HOME/sensory-engine"
VENV="$ENGINE/.venv"
PY_BOOT="/Library/Frameworks/Python.framework/Versions/3.14/bin/python3"
command -v "$PY_BOOT" >/dev/null 2>&1 || PY_BOOT="python3"

# 1. venv (only if missing)
if [ ! -x "$VENV/bin/python" ]; then
  echo "[20-python] creating venv at $VENV"
  "$PY_BOOT" -m venv "$VENV" || exit 1
  "$VENV/bin/python" -m pip install --quiet --upgrade pip
fi

PIP="$VENV/bin/pip"
PYV="$VENV/bin/python"

# 2. packages: "pip-name:import-name" pairs; install only what fails to import.
PKGS=(
  "pillow:PIL"
  "numpy:numpy"
  "opencv-python-headless:cv2"
  "onnxruntime:onnxruntime"
  "rembg[cli]:rembg"
  "scenedetect:scenedetect"
  "python-docx:docx"
  "python-pptx:pptx"
  "faster-whisper:faster_whisper"
  "yt-dlp:yt_dlp"
  "playwright:playwright"
  "defusedxml:defusedxml"
)
# NOTE: vtracer is deliberately ABSENT here — its PyO3 wheel SEGFAULTS on
# Python 3.14 arm64 (pointer-auth failure in extract_arguments_fastcall).
# It lives in a 3.13 sidecar venv instead: see 25-vtracer313.sh + bin/vtracer-convert.
MISSING=()
for pair in "${PKGS[@]}"; do
  pip_name="${pair%%:*}"; mod="${pair##*:}"
  "$PYV" -c "import $mod" >/dev/null 2>&1 || MISSING+=("$pip_name")
done
if [ "${#MISSING[@]}" -gt 0 ]; then
  echo "[20-python] installing: ${MISSING[*]}"
  "$PIP" install --quiet "${MISSING[@]}" || exit 1
else
  echo "[20-python] all packages present"
fi

# 3. sanity: vtracer must NOT be importable from this venv (it crashes on 3.14).
if "$PYV" -c "import vtracer" >/dev/null 2>&1; then
  echo "[20-python] removing vtracer from 3.14 venv (segfaults on this python)"
  "$PIP" uninstall --quiet -y vtracer || exit 1
fi

echo "[20-python] OK ($("$PYV" -V))"
exit 0
