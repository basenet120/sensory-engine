#!/bin/bash
# smoke.sh — brew-breakage canary (FIXPLAN item 1, added 2026-07-27).
#
# WHY: brew installs auto-upgrade shared deps (jpeg-xl→ffmpeg dylib breakage
# bit twice); nothing detected it until a real job failed. Run this after ANY
# brew session. Each check prints "ok <name>" or "FAIL <name>: <first stderr
# line>" — dyld errors name the missing dylib, so the first line is surfaced.
# Exit code = number of failed checks. Target: <10s total.
set -u
. "$HOME/sensory-engine/bin/env.sh"
ENGINE="$HOME/sensory-engine"
TMPD="$(mktemp -d "${TMPDIR:-/tmp}/smoke.XXXXXX")"
trap 'rm -rf "$TMPD"' EXIT
FAILS=0

check() {  # check <name> <cmd...>
  local name="$1"; shift
  local err="$TMPD/$name.err"
  if "$@" >/dev/null 2>"$err"; then
    echo "ok $name"
  else
    FAILS=$((FAILS+1))
    echo "FAIL $name: $(head -1 "$err" 2>/dev/null || echo 'no stderr')"
  fi
}

# 1. ffmpeg: real lavfi render to null (exercises codecs + dylibs, not just -version)
check ffmpeg ffmpeg -hide_banner -v error -f lavfi -i sine=frequency=440:duration=0.2 -f null -
# 2. ffprobe
check ffprobe ffprobe -version
# 3. magick freetype annotate — explicit -font is load-bearing (default-font
#    lookup can succeed while freetype/font config is broken)
check magick-annotate magick -size 200x60 xc:white -font "$SENSORY_FONT" \
  -pointsize 24 -annotate +10+40 "smoke" "$TMPD/annotate.png"
# 4. weasyprint import in the main venv (needs DYLD fallback per engine doctrine)
check weasyprint env DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib \
  "$ENGINE/.venv/bin/python" -c "import weasyprint"
# 5. vtracer import in the 3.13 sidecar
check vtracer313 "$ENGINE/.venv313/bin/python" -c "import vtracer"
# 6. soffice
check soffice "${SOFFICE:-soffice}" --version
# 7. sox
check sox sox --version
# 8. fluidsynth
check fluidsynth fluidsynth --version
# 9. ffmpeg-full (static second binary) — conditional; installed by its own module
if [ -x "$ENGINE/bin/ffmpeg-full" ]; then
  check ffmpeg-full "$ENGINE/bin/ffmpeg-full" -version
else
  echo "skip ffmpeg-full (not installed)"
fi
# 10. blender (previz layer) — conditional; installed by setup.d/70-blender.sh.
#     --version is enough as canary (cask app bundle, no brew dylib linkage).
if command -v blender >/dev/null 2>&1; then
  check blender blender --version
else
  echo "skip blender (not installed)"
fi

exit "$FAILS"
