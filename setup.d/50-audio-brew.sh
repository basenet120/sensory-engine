#!/bin/bash
# 50-audio-brew.sh — auditory engine: brew binaries + model assets (idempotent)
set -uo pipefail
AUDIO="$HOME/sensory-engine/audio"
MODELS="$AUDIO/assets/models"
SF2DIR="$AUDIO/assets/sf2"
RNNN_MODEL="${RNNN_MODEL:-$MODELS/sh.rnnn}"
SOUNDFONT="${SOUNDFONT:-$SF2DIR/FluidR3_GM.sf2}"
mkdir -p "$MODELS" "$SF2DIR"

brew_retry() {  # brew install with lock retry (parallel lanes share brew)
  local f="$1" i
  for i in 1 2 3 4 5; do
    if brew install "$f" >/dev/null 2>&1; then return 0; fi
    sleep 30
  done
  echo "WARN: brew install $f failed after retries" >&2; return 1
}

RC=0
# formula -> representative binary
for pair in sox:sox opus-tools:opusenc fluid-synth:fluidsynth chromaprint:fpcalc \
            aubio:aubioonset whisper-cpp:whisper-cli uv:uv fdk-aac:__lib__; do
  formula="${pair%%:*}"; bin="${pair##*:}"
  if [ "$bin" = "__lib__" ]; then
    brew list --versions "$formula" >/dev/null 2>&1 || brew_retry "$formula" || RC=1
  else
    command -v "$bin" >/dev/null 2>&1 || brew_retry "$formula" || RC=1
  fi
done

# audiowaveform (bbc tap, source build ~2min first time)
if ! command -v audiowaveform >/dev/null 2>&1; then
  brew_retry bbc/audiowaveform/audiowaveform || brew_retry audiowaveform || RC=1
fi

dl() {  # dl <url> <dest> <min_bytes>
  local url="$1" dest="$2" min="$3" sz
  sz=$(stat -f%z "$dest" 2>/dev/null || echo 0)
  [ "$sz" -ge "$min" ] && return 0
  curl -sL --max-time 600 "$url" -o "$dest.part" || { rm -f "$dest.part"; return 1; }
  sz=$(stat -f%z "$dest.part" 2>/dev/null || echo 0)
  if [ "$sz" -ge "$min" ]; then mv "$dest.part" "$dest"; else
    echo "WARN: $dest download too small ($sz < $min)" >&2; rm -f "$dest.part"; return 1
  fi
}

# RNNoise models (~290KB each, sanity >10KB). bd = default ($RNNN_MODEL, won the
# 2026-07-27 3-model A/B — audio/recipes/master-denoise.md); sh kept as alternate.
# Explicit dests (NOT $RNNN_MODEL) so an inherited env var can't cross the files.
dl "https://raw.githubusercontent.com/GregorR/rnnoise-models/master/somnolent-hogwash-2018-09-01/sh.rnnn" \
   "$MODELS/sh.rnnn" 10240 || RC=1
dl "https://raw.githubusercontent.com/GregorR/rnnoise-models/master/beguiling-drafter-2018-08-30/bd.rnnn" \
   "$MODELS/bd.rnnn" 10240 || RC=1

# whisper.cpp ggml-base.en (~148MB, sanity >100MB)
dl "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin" \
   "$MODELS/ggml-base.en.bin" 100000000 || RC=1

# FluidR3 GM soundfont (~148MB, sanity >100MB). keymusician S3 zip is DEAD
# (returns 298-byte error page); osuosl musescore tarball is the working source.
sz=$(stat -f%z "$SOUNDFONT" 2>/dev/null || echo 0)
if [ "$sz" -lt 100000000 ]; then
  tmp=$(mktemp -d)
  if curl -sL --max-time 600 "https://ftp.osuosl.org/pub/musescore/soundfont/fluid-soundfont.tar.gz" \
       -o "$tmp/fs.tar.gz" && tar xzf "$tmp/fs.tar.gz" -C "$tmp"; then
    sf=$(find "$tmp" -iname '*.sf2' | head -1)
    if [ -n "$sf" ] && [ "$(stat -f%z "$sf")" -ge 100000000 ]; then
      mv "$sf" "$SOUNDFONT"
    else echo "WARN: soundfont extract failed" >&2; RC=1; fi
  else echo "WARN: soundfont download failed" >&2; RC=1; fi
  rm -rf "$tmp"
fi

exit $RC
