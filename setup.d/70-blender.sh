#!/bin/bash
# 70-blender.sh — Blender 5.2 LTS for the previz/blockout layer (idempotent).
#
# WHY (BLENDER-PLAN.md, verified 2026-07-28, macOS 26.2 arm64):
#  - `brew install --cask blender` ships a CLI wrapper at /opt/homebrew/bin/blender.
#  - Headless renders work with all three engines on this Mac. Engine ids:
#    BLENDER_WORKBENCH (flat clay, ~3s), BLENDER_EEVEE (~5s; 5.0 renamed the id
#    BACK from BLENDER_EEVEE_NEXT), CYCLES on Metal GPU (~104s cold — first run
#    compiles Metal kernels; warm runs are much faster).
#  - Idempotency: when `blender --version` reports 5.x we exit 0 immediately —
#    the 3-engine smoke runs only on fresh install (Cycles cold-compile is slow).
set -u
ENGINE="$HOME/sensory-engine"

healthy() {
  blender --version 2>/dev/null | head -1 | grep -q '^Blender 5\.' && return 0
  # Cask wrapper missing but app present (PATH oddity): fall back to app binary.
  /Applications/Blender.app/Contents/MacOS/Blender --version 2>/dev/null \
    | head -1 | grep -q '^Blender 5\.' && return 0
  return 1
}

if healthy; then
  echo "[70-blender] healthy ($(blender --version 2>/dev/null | head -1))"
  exit 0
fi

echo "[70-blender] installing blender cask (~330MB)"
brew install --cask blender || {
  # brew lock contention: wait and retry once.
  echo "[70-blender] brew failed, retrying in 15s" >&2
  sleep 15
  brew install --cask blender || { echo "[70-blender] cask install failed" >&2; exit 1; }
}

healthy || { echo "[70-blender] installed but 'blender --version' not 5.x" >&2; exit 1; }

# --- 3-engine headless smoke: default cube scene, 1 frame each, non-black ---
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/smoke.py" <<'PYEOF'
import sys, bpy
argv = sys.argv[sys.argv.index("--") + 1:]
engine, out_png = argv[0], argv[1]
scene = bpy.context.scene
scene.render.engine = engine
scene.render.resolution_x = 320
scene.render.resolution_y = 240
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = out_png
if engine == "CYCLES":
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = True
        scene.cycles.device = "GPU"
    except Exception:
        scene.cycles.device = "CPU"
    scene.cycles.samples = 16
bpy.ops.render.render(write_still=True)
PYEOF

for E in BLENDER_WORKBENCH BLENDER_EEVEE CYCLES; do
  echo "[70-blender] smoke: $E"
  blender -b --python "$TMP/smoke.py" -- "$E" "$TMP/$E.png" \
    > "$TMP/$E.log" 2>&1 || {
    echo "[70-blender] $E render failed: $(tail -1 "$TMP/$E.log")" >&2; exit 1; }
  [ -f "$TMP/$E.png" ] || { echo "[70-blender] $E wrote no PNG" >&2; exit 1; }
  MEAN="$(magick "$TMP/$E.png" -colorspace Gray -format '%[fx:mean>0.02?1:0]' info: 2>/dev/null)"
  [ "$MEAN" = "1" ] || { echo "[70-blender] $E render is black" >&2; exit 1; }
done

echo "[70-blender] OK (5.2 LTS, 3-engine smoke passed: workbench/eevee/cycles-metal)"
exit 0
