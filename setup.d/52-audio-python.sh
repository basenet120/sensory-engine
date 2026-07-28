#!/bin/bash
# 52-audio-python.sh — light audio venv ($VENV_AUDIO) + $0 TTS lanes (piper, kokoro, edge-tts).
# Idempotent: check-before-install, size-sanity on model downloads, exit 0 when healthy.
set -u

. "$HOME/sensory-engine/audio/bin/env.sh"

PY_BASE="$HOME/sensory-engine/.venv/bin/python3.14"
V="$VENV_AUDIO"
PIP="$V/bin/pip"
PYV="$V/bin/python"
FAIL=0

log() { echo "[52-audio-python] $*"; }

# --- 1. venv ---
if [ ! -x "$PYV" ]; then
  log "creating venv $V"
  "$PY_BASE" -m venv "$V" || { log "FATAL: venv creation failed"; exit 1; }
  "$PYV" -m pip install --quiet --upgrade pip
fi

# python.org builds lack system CA wiring; use certifi for all downloads below.
CERT="$("$PYV" -c 'import certifi,sys; sys.stdout.write(certifi.where())' 2>/dev/null || true)"
[ -n "$CERT" ] && export SSL_CERT_FILE="$CERT"

# --- 2. packages: separate pip invocation per package, import-verified ---
# pip-name:import-name
PKGS="pydub:pydub librosa:librosa soundfile:soundfile pedalboard:pedalboard \
noisereduce:noisereduce mutagen:mutagen eyed3:eyed3 mido:mido feedgen:feedgen \
edge-tts:edge_tts faster-whisper:faster_whisper essentia:essentia piper-tts:piper kokoro-onnx:kokoro_onnx"
for pair in $PKGS; do
  pkg="${pair%%:*}"; mod="${pair##*:}"
  if ! "$PYV" -c "import $mod" >/dev/null 2>&1; then
    log "installing $pkg"
    "$PIP" install --quiet "$pkg" || { log "ERROR: pip install $pkg failed"; FAIL=1; continue; }
    "$PYV" -c "import $mod" >/dev/null 2>&1 || { log "ERROR: $pkg installed but 'import $mod' fails"; FAIL=1; }
  fi
done
# refresh cert path in case certifi arrived with the installs above
if [ -z "${SSL_CERT_FILE:-}" ]; then
  CERT="$("$PYV" -c 'import certifi,sys; sys.stdout.write(certifi.where())' 2>/dev/null || true)"
  [ -n "$CERT" ] && export SSL_CERT_FILE="$CERT"
fi

# NOTE (deliberate): basic-pitch is NOT installed — no cp314 path (coremltools has no
# cp314 wheel; older basic-pitch pins numpy<1.24 whose sdist won't build on 3.14).
# Audio->MIDI degrades to librosa onset/pyin.

# --- 3. piper voice (size sanity: onnx ~63MB) ---
PIPER_DIR="$AUDIO/assets/models/piper"
PIPER_ONNX="$PIPER_DIR/en_US-lessac-medium.onnx"
mkdir -p "$PIPER_DIR"
if [ ! -f "$PIPER_ONNX" ] || [ "$(stat -f%z "$PIPER_ONNX" 2>/dev/null || echo 0)" -lt 50000000 ]; then
  log "downloading piper voice en_US-lessac-medium"
  "$PYV" -m piper.download_voices en_US-lessac-medium --data-dir "$PIPER_DIR" \
    || { log "ERROR: piper voice download failed"; FAIL=1; }
fi
if [ -f "$PIPER_ONNX" ] && [ "$(stat -f%z "$PIPER_ONNX" 2>/dev/null || echo 0)" -lt 50000000 ]; then
  log "ERROR: piper voice too small ($(stat -f%z "$PIPER_ONNX") bytes)"; FAIL=1
fi

# --- 3b. commercial-default piper voice: en_US-ljspeech-high (onnx ~114MB) ---
# Winner of the 2026-07-27 license screening (public-domain LJSpeech data,
# trained from scratch — no Blizzard-2013 lineage). Lessac stays for drafts.
LJS_ONNX="$PIPER_DIR/en_US-ljspeech-high.onnx"
if [ ! -f "$LJS_ONNX" ] || [ "$(stat -f%z "$LJS_ONNX" 2>/dev/null || echo 0)" -lt 100000000 ]; then
  log "downloading piper voice en_US-ljspeech-high"
  "$PYV" -m piper.download_voices en_US-ljspeech-high --data-dir "$PIPER_DIR" \
    || { log "ERROR: piper ljspeech voice download failed"; FAIL=1; }
fi
if [ -f "$LJS_ONNX" ] && [ "$(stat -f%z "$LJS_ONNX" 2>/dev/null || echo 0)" -lt 100000000 ]; then
  log "ERROR: piper ljspeech voice too small ($(stat -f%z "$LJS_ONNX") bytes)"; FAIL=1
fi

# --- 4. kokoro model + voices (size sanity: onnx ~325MB, voices ~28MB) ---
KOKO_DIR="$AUDIO/assets/models/kokoro"
KOKO_URL="https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0"
mkdir -p "$KOKO_DIR"
kget() { # file min_bytes
  f="$KOKO_DIR/$1"; min="$2"
  sz="$(stat -f%z "$f" 2>/dev/null || echo 0)"
  if [ "$sz" -lt "$min" ]; then
    log "downloading kokoro $1"
    curl -sSL -o "$f" "$KOKO_URL/$1" || { log "ERROR: download $1 failed"; FAIL=1; return; }
    sz="$(stat -f%z "$f" 2>/dev/null || echo 0)"
    [ "$sz" -lt "$min" ] && { log "ERROR: $1 too small ($sz bytes)"; FAIL=1; }
  fi
}
kget kokoro-v1.0.onnx 300000000
kget voices-v1.0.bin  20000000

# --- 5. test fixture: C-major MIDI (other lanes + gauntlet reuse this file) ---
MIDI="$AUDIO_TEST/midi-cmajor.mid"
if [ ! -s "$MIDI" ]; then
  log "writing $MIDI"
  "$PYV" - "$MIDI" <<'EOF' || FAIL=1
import sys, mido
mid = mido.MidiFile(ticks_per_beat=480)
tr = mido.MidiTrack(); mid.tracks.append(tr)
tr.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(120), time=0))
for n in [60,62,64,65,67,69,71,72]:
    tr.append(mido.Message('note_on', note=n, velocity=90, time=0))
    tr.append(mido.Message('note_off', note=n, velocity=0, time=960))
tr.append(mido.MetaMessage('end_of_track', time=0))
mid.save(sys.argv[1])
EOF
fi

if [ "$FAIL" -ne 0 ]; then
  log "UNHEALTHY: one or more components failed (see errors above)"
  exit 1
fi
log "healthy"
exit 0
