#!/usr/bin/env bash
# setup.d/40-pollinations.sh — verify the $0 always-works image generation baseline.
# Idempotent: checks before doing anything; exits 0 on a healthy system.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

GEN="$HOME/sensory-engine/bin/gen-image.sh"
SMOKE="$HOME/sensory-engine/assets/generated/pollinations-smoke.jpg"
mkdir -p "$HOME/sensory-engine/assets/generated"

# 1. ImageMagick is required for output validation
if ! command -v magick >/dev/null 2>&1; then
  echo "[pollinations-setup] ImageMagick missing; installing via brew" >&2
  for i in 1 2 3 4 5; do
    if brew install imagemagick; then break; fi
    echo "[pollinations-setup] brew failed (possibly locked), retry $i in 30s" >&2
    sleep 30
  done
  command -v magick >/dev/null 2>&1 || { echo "[pollinations-setup] magick still missing" >&2; exit 1; }
fi
magick --version >/dev/null

# 2. gen-image.sh must exist and be executable (installed by the pollinations lane)
if [ ! -x "$GEN" ]; then
  echo "[pollinations-setup] $GEN missing or not executable" >&2
  exit 1
fi

# 3. Smoke image: only regenerate if absent or not decodable
if [ -s "$SMOKE" ] && magick identify "$SMOKE" >/dev/null 2>&1; then
  echo "[pollinations-setup] smoke image already present and valid: $SMOKE"
else
  echo "[pollinations-setup] generating smoke image via pollinations" >&2
  "$GEN" "a red cube on a white table, studio lighting" "$SMOKE" 512x512
fi

echo "[pollinations-setup] OK"
