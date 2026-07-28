#!/bin/bash
# Shared environment for every Sensory Engine recipe and script.
# Source this first:  . "$HOME/sensory-engine/bin/env.sh"
ENGINE="$HOME/sensory-engine"

# ImageMagick: this machine has IM7 (brew). $IM is the dispatcher binary;
# legacy names (convert/identify/montage) also exist as IM7 shims.
if command -v magick >/dev/null 2>&1; then
  IM="magick"; IM_MAJOR=7
elif command -v convert >/dev/null 2>&1; then
  IM="convert"; IM_MAJOR=6
else
  IM=""; IM_MAJOR=0
fi
export IM IM_MAJOR

# Python venv (created by setup.d) — all pip tools (rembg, faster-whisper,
# playwright, python-pptx, ...) live here, isolated from system python.
VENV="$ENGINE/.venv"
export VENV
if [ -d "$VENV/bin" ]; then
  PATH="$VENV/bin:$PATH"
fi

# Engine-local binaries (mozcjpeg symlink, helper scripts).
PATH="$ENGINE/bin:$PATH"
export PATH

# LibreOffice headless (cask installs the .app bundle; soffice is inside it).
if command -v soffice >/dev/null 2>&1; then
  SOFFICE="$(command -v soffice)"
elif [ -x "/Applications/LibreOffice.app/Contents/MacOS/soffice" ]; then
  SOFFICE="/Applications/LibreOffice.app/Contents/MacOS/soffice"
else
  SOFFICE=""
fi
export SOFFICE

# Chrome for Playwright (channel install — no browser download needed).
if [ -d "/Applications/Google Chrome.app" ]; then
  export SENSORY_CHROME_CHANNEL="chrome"
fi

# A font file that always exists on macOS, for ffmpeg drawtext etc.
export SENSORY_FONT="/System/Library/Fonts/Supplemental/Arial.ttf"
[ -f "$SENSORY_FONT" ] || export SENSORY_FONT="/System/Library/Fonts/Helvetica.ttc"

export ASSETS_TEST="$ENGINE/assets/test"
export ASSETS_GEN="$ENGINE/assets/generated"

# Full-featured STATIC ffmpeg (drawtext + libass + aac_at + libvmaf; zero brew
# dylibs). Installed by setup.d/15-ffmpeg-full.sh. brew ffmpeg stays default;
# use these only for drawtext/subtitles lanes.
if [ -x "$ENGINE/bin/ffmpeg-full" ]; then
  export FFMPEG_FULL="$ENGINE/bin/ffmpeg-full"
fi
if [ -x "$ENGINE/bin/ffprobe-full" ]; then
  export FFPROBE_FULL="$ENGINE/bin/ffprobe-full"
fi
