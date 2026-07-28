#!/bin/bash
# T02-cutout-vector.sh <outdir>
# Run bin/cutout-vector.sh on fixture-logo.png; assert alpha cutout with fully
# transparent corners, XML-valid SVGs with viewBox, rsvg render, and a
# magenta-flatten background-removal proof.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T02-cutout-vector.sh <outdir>}"
mkdir -p "$OUT"
SRC="$ASSETS_TEST/fixture-logo.png"
[ -f "$SRC" ] || { echo "FAIL: missing fixture $SRC"; exit 1; }

"$HOME/sensory-engine/bin/cutout-vector.sh" "$SRC" "$OUT" >/dev/null

# --- cutout.png: alpha channel present ---
ALPHA=$(magick identify -format '%A' "$OUT/cutout.png")
[ "$ALPHA" != "Undefined" ] || { echo "FAIL: cutout.png alpha is Undefined"; exit 1; }

# --- all 4 corners fully transparent (pixel alpha == 0) ---
W=$(magick identify -format '%w' "$OUT/cutout.png")
H=$(magick identify -format '%h' "$OUT/cutout.png")
X=$((W - 1)); Y=$((H - 1))
for C in "0,0" "$X,0" "0,$Y" "$X,$Y"; do
  A=$(magick "$OUT/cutout.png" -format "%[fx:u.p{$C}.a]" info:)
  [ "$A" = "0" ] || { echo "FAIL: corner ($C) alpha=$A, expected 0"; exit 1; }
done

# --- mono.svg + color.svg parse as XML (defusedxml if available) + viewBox ---
for S in mono.svg color.svg; do
  python - "$OUT/$S" <<'PYEOF'
import sys
try:
    from defusedxml.ElementTree import parse
    lib = "defusedxml"
except ImportError:
    from xml.etree.ElementTree import parse
    lib = "xml.etree"
root = parse(sys.argv[1]).getroot()
assert root.tag.endswith('svg'), f"root tag {root.tag} is not svg"
print(f"XML OK ({lib}): {sys.argv[1]} root={root.tag}")
PYEOF
  grep -q 'viewBox=' "$OUT/$S" || { echo "FAIL: $S has no viewBox"; exit 1; }
done

# --- rsvg-convert renders mono.svg at 1024px; identify must succeed ---
rsvg-convert -w 1024 -o "$OUT/mono-render-1024.png" "$OUT/mono.svg"
RID=$(magick identify -format '%wx%h %m' "$OUT/mono-render-1024.png")
echo "$RID" | grep -q '^1024x.* PNG' || { echo "FAIL: rsvg render identify '$RID' not a 1024px PNG"; exit 1; }

# --- background removal proof: flatten on magenta, corners must be pure magenta ---
magick "$OUT/cutout.png" -background magenta -flatten "$OUT/proof-magenta.png"
for C in "0,0" "$X,0" "0,$Y" "$X,$Y"; do
  HEX=$(magick "$OUT/proof-magenta.png" -format "%[hex:p{$C}]" info:)
  case "$HEX" in
    FF00FF|FF00FFFF) : ;;  # pure magenta (opaque alpha byte allowed)
    *) echo "FAIL: magenta-flatten corner ($C) is #$HEX, expected pure magenta"; exit 1 ;;
  esac
done

echo "PROOF: cutout ${W}x${H} alpha=$ALPHA, 4 corners alpha=0 and pure magenta on flatten, mono/color SVGs XML-valid with viewBox, rsvg 1024px render OK"
exit 0
