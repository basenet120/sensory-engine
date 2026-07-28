#!/bin/bash
# 10-brew.sh — Sensory Engine brew lane: image/doc/media CLI tools, fonts, LibreOffice.
# Idempotent: checks before installing, exits 0 on an already-healthy system.
set -u

BREW="/opt/homebrew/bin/brew"
ENGINE="$HOME/sensory-engine"
FAIL=0

brew_retry() {
  # Retry on Homebrew lock contention (another lane may be using brew).
  local attempt=1
  while [ $attempt -le 5 ]; do
    local out
    out=$("$BREW" "$@" 2>&1) && { printf '%s\n' "$out"; return 0; }
    if printf '%s' "$out" | grep -qiE 'lock|another active'; then
      echo "brew lock detected, waiting 30s (attempt $attempt/5)..." >&2
      sleep 30
      attempt=$((attempt + 1))
    else
      printf '%s\n' "$out" >&2
      return 1
    fi
  done
  return 1
}

FORMULAE="ffmpeg imagemagick ghostscript tesseract webp libheif vips exiftool poppler mupdf-tools pandoc gifsicle qrencode pngquant jpegoptim potrace oxipng librsvg mozjpeg weasyprint"

for f in $FORMULAE; do
  if ! "$BREW" list --formula "$f" >/dev/null 2>&1; then
    echo "Installing formula: $f"
    brew_retry install "$f" || { echo "FAILED: $f" >&2; FAIL=1; }
  fi
done

# mozjpeg is keg-only: expose cjpeg as mozcjpeg in the engine bin (no sudo).
MOZ_CJPEG="$("$BREW" --prefix mozjpeg 2>/dev/null)/bin/cjpeg"
if [ -x "$MOZ_CJPEG" ]; then
  mkdir -p "$ENGINE/bin"
  if [ ! -x "$ENGINE/bin/mozcjpeg" ]; then
    ln -sf "$MOZ_CJPEG" "$ENGINE/bin/mozcjpeg"
  fi
  "$ENGINE/bin/mozcjpeg" -version >/dev/null 2>&1 || { echo "FAILED: mozcjpeg symlink broken" >&2; FAIL=1; }
else
  echo "FAILED: mozjpeg cjpeg not found" >&2; FAIL=1
fi

# Inter font (cask; installs into ~/Library/Fonts for non-sudo installs).
if ! "$BREW" list --cask font-inter >/dev/null 2>&1; then
  echo "Installing cask: font-inter"
  brew_retry install --cask font-inter || { echo "FAILED: font-inter" >&2; FAIL=1; }
fi

# LibreOffice (~1GB download) — only if the app bundle is absent.
if [ ! -d "/Applications/LibreOffice.app" ]; then
  echo "Installing cask: libreoffice"
  brew_retry install --cask libreoffice || { echo "FAILED: libreoffice" >&2; FAIL=1; }
fi

if [ $FAIL -eq 0 ]; then
  echo "10-brew.sh: all brew-lane tools present."
fi
exit $FAIL
