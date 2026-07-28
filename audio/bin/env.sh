#!/bin/bash
# Auditory Engine environment. Source AFTER (or instead of) the image env:
#   . "$HOME/sensory-engine/audio/bin/env.sh"
# Layers on the Sensory Engine's env.sh and adds the audio organs.
. "$HOME/sensory-engine/bin/env.sh"

AUDIO="$HOME/sensory-engine/audio"
export AUDIO

# Light audio venv: pydub/librosa/piper/kokoro/edge-tts/mido/mutagen/faster-whisper.
VENV_AUDIO="$AUDIO/.venv-audio"
export VENV_AUDIO
[ -d "$VENV_AUDIO/bin" ] && PATH="$VENV_AUDIO/bin:$PATH"

# Heavy torch venv: demucs/pyannote/panns/musicgen/chatterbox. Call explicitly:
#   "$VENV_TORCH/bin/python" -m demucs ...
VENV_TORCH="$AUDIO/.venv-torch"
export VENV_TORCH

PATH="$AUDIO/bin:$PATH"
export PATH

# Model/asset anchors
export RNNN_MODEL="$AUDIO/assets/models/bd.rnnn"          # ffmpeg arnndn weights (bd won 3-model A/B 2026-07-27; sh/lq kept alongside)
export SOUNDFONT="$AUDIO/assets/sf2/FluidR3_GM.sf2"       # MIT-licensed GM soundfont
export AUDIO_TEST="$AUDIO/assets/test"
export AUDIO_GEN="$AUDIO/assets/generated"
export AUDIO_LEDGER="$AUDIO/assets/generated/LEDGER.tsv"  # per-asset license ledger

# Format canon: ASR input = 16 kHz mono; delivery = 44.1/48 kHz; sox always -b 16.
export ASR_RATE=16000
export DELIVERY_RATE=48000
