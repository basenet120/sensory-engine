#!/bin/bash
# T11-previz — Blender clay blockout layer. Renders a minimal inline spec
# (2 objects + dolly, 12 frames, 320x320 workbench) via previz-render, then
# asserts frame count, non-black pixels, and a sane yuv420p mp4.
# SKIPs (77) on machines without Blender — the previz layer is optional.
# usage: bash T11-previz.sh <outdir>
set -u -o pipefail
. "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T11-previz.sh <outdir>}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"   # resolve /tmp symlink for downstream tools
fail() { echo "FAIL: $*" >&2; exit 1; }

# ------------------------------------------------------------ blender gate
# same search order as previz/bin/previz-render
BLENDER=""
for cand in "$(command -v blender || true)" \
            "/opt/homebrew/bin/blender" \
            "/Applications/Blender.app/Contents/MacOS/Blender"; do
  if [ -n "$cand" ] && [ -x "$cand" ]; then BLENDER="$cand"; break; fi
done
if [ -z "$BLENDER" ]; then
  echo "SKIP: blender not installed (brew install --cask blender) — previz layer absent"
  exit 77
fi

# ------------------------------------------------------------ inline spec
FRAMES=12
SPEC="$OUT/t11-spec.json"
cat > "$SPEC" <<EOF
{
  "objects": [
    { "kind": "ground", "id": "floor", "scale": [30, 30, 1] },
    { "kind": "box", "id": "hero", "color": "red", "pos": [0, 0, 0.5] },
    { "kind": "sphere", "id": "orb", "color": "cyan", "pos": [1.6, 1.0, 0.5] }
  ],
  "camera": { "rig": "dolly", "focal": 35,
              "from": [6, -6, 3], "to": [3, -3, 2], "target": [0.5, 0.3, 0.6] },
  "lights": { "preset": "three_point" },
  "render": { "engine": "workbench", "res": [320, 320], "fps": 24,
              "frames": $FRAMES, "out": "t11" }
}
EOF

RENDER_OUT="$OUT/render"
rm -rf "$RENDER_OUT"
"$HOME/sensory-engine/previz/bin/previz-render" "$SPEC" "$RENDER_OUT" \
  > "$OUT/previz-render.log" 2>&1 || { cat "$OUT/previz-render.log" >&2
    fail "previz-render exited nonzero"; }

# ------------------------------------------------------------ frame asserts
N_PNG=$(ls "$RENDER_OUT/frames" 2>/dev/null | grep -c '\.png$')
[ "$N_PNG" -eq "$FRAMES" ] || fail "expected $FRAMES frame PNGs, found $N_PNG"

# every frame non-black: gray mean must clear a real threshold (clay scene
# measures ~0.41; black renders measure ~0.0)
MIN_MEAN=1.0
for f in "$RENDER_OUT/frames/"f*.png; do
  MEAN=$(magick "$f" -colorspace gray -format "%[fx:mean]" info:) \
    || fail "frame does not decode: $f"
  awk -v m="$MEAN" 'BEGIN{exit !(m > 0.05)}' \
    || fail "frame near-black (mean=$MEAN): $f"
  MIN_MEAN=$(awk -v a="$MEAN" -v b="$MIN_MEAN" 'BEGIN{print (a<b)?a:b}')
done

[ -s "$RENDER_OUT/t11-f0.png" ] || fail "frame-0 still missing"

# ------------------------------------------------------------ mp4 asserts
MP4="$RENDER_OUT/t11.mp4"
[ -s "$MP4" ] || fail "mp4 missing"
PIX=$(ffprobe -v error -select_streams v:0 -show_entries stream=pix_fmt \
      -of csv=p=0 "$MP4") || fail "ffprobe cannot read mp4"
[ "$PIX" = "yuv420p" ] || fail "pix_fmt=$PIX, expected yuv420p"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$MP4")
# 12 frames @ 24fps = 0.5s; allow container rounding
awk -v d="$DUR" 'BEGIN{exit !(d > 0.45 && d < 0.56)}' \
  || fail "duration=${DUR}s, expected ~0.5s (12f @ 24fps)"

echo "PROOF: dolly blockout rendered headless — $N_PNG/$FRAMES frames non-black (min gray mean=$MIN_MEAN), t11.mp4 yuv420p ${DUR}s @24fps"
exit 0
