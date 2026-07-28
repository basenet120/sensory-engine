#!/bin/bash
# 15-ffmpeg-full.sh — full-featured STATIC ffmpeg as a SECOND binary (idempotent).
#
# WHY THIS EXISTS (verified 2026-07-27, macOS 26.2 arm64):
#  - brew ffmpeg has NO drawtext and NO libass; text/subtitles need magick
#    overlay gymnastics. This static build (martin-riedl.de, 8.1.2) has
#    drawtext + libass + aac_at + libvmaf.
#  - It links ZERO /opt/homebrew dylibs (otool -L proven), so it is immune to
#    the brew-upgrade dylib-breakage class that bit brew ffmpeg twice.
#  - It is installed ALONGSIDE brew ffmpeg as ffmpeg-full/ffprobe-full — brew
#    ffmpeg stays the default; recipes reference $FFMPEG_FULL for the
#    drawtext/subtitles lanes only.
#
# PINNED versioned URL + sha256 (from the FIXPLAN research pass; the /latest
# URL is a moving target — never switch to it).
set -u
ENGINE="$HOME/sensory-engine"
BIN="$ENGINE/bin"
BASE_URL="https://ffmpeg.martin-riedl.de/download/macos/arm64/1783011502_8.1.2"
FFMPEG_ZIP_SHA256="ef1aa60006c7b77ce170c1608c08d8e4ba1c30c5746f2ac986ded932d0ac2c3c"

healthy() {
  [ -x "$BIN/ffmpeg-full" ] && [ -x "$BIN/ffprobe-full" ] || return 1
  # Functional: the whole point is drawtext + subtitles(libass).
  local n
  n=$("$BIN/ffmpeg-full" -hide_banner -filters 2>/dev/null \
      | grep -cE ' (drawtext|subtitles) ') || return 1
  [ "$n" -ge 2 ] || return 1
  "$BIN/ffprobe-full" -version >/dev/null 2>&1 || return 1
  return 0
}

if healthy; then
  echo "[15-ffmpeg-full] healthy (drawtext+subtitles present)"
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- ffmpeg (sha256-pinned: NEVER install if the hash mismatches) ---
echo "[15-ffmpeg-full] downloading ffmpeg.zip (28.2MB, pinned 8.1.2)"
curl -fsSL --retry 3 -o "$TMP/ffmpeg.zip" "$BASE_URL/ffmpeg.zip" || {
  echo "[15-ffmpeg-full] download failed" >&2; exit 1; }
GOT="$(shasum -a 256 "$TMP/ffmpeg.zip" | awk '{print $1}')"
if [ "$GOT" != "$FFMPEG_ZIP_SHA256" ]; then
  echo "[15-ffmpeg-full] SHA256 MISMATCH: got $GOT — refusing to install" >&2
  exit 1
fi
unzip -o -q "$TMP/ffmpeg.zip" -d "$TMP/ff" || exit 1
[ -f "$TMP/ff/ffmpeg" ] || { echo "[15-ffmpeg-full] no ffmpeg in zip" >&2; exit 1; }
install -m 755 "$TMP/ff/ffmpeg" "$BIN/ffmpeg-full"

# --- ffprobe (same pinned release dir; verified functionally below) ---
echo "[15-ffmpeg-full] downloading ffprobe.zip"
curl -fsSL --retry 3 -o "$TMP/ffprobe.zip" "$BASE_URL/ffprobe.zip" || {
  echo "[15-ffmpeg-full] ffprobe download failed" >&2; exit 1; }
unzip -o -q "$TMP/ffprobe.zip" -d "$TMP/fp" || exit 1
[ -f "$TMP/fp/ffprobe" ] || { echo "[15-ffmpeg-full] no ffprobe in zip" >&2; exit 1; }
install -m 755 "$TMP/fp/ffprobe" "$BIN/ffprobe-full"

# --- functional + independence proof ---
healthy || { echo "[15-ffmpeg-full] installed but health check failed" >&2; exit 1; }
if [ "$(otool -L "$BIN/ffmpeg-full" | grep -c /opt/homebrew)" -ne 0 ]; then
  echo "[15-ffmpeg-full] WARNING: binary links brew dylibs (not static?)" >&2
  exit 1
fi
echo "[15-ffmpeg-full] OK (installed, drawtext+subtitles, zero brew dylibs)"
exit 0
