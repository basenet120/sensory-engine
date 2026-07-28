#!/bin/bash
# cutout-vector.sh <in.png> <outdir>
# End-to-end: rembg background removal -> cutout.png
#             + potrace mono vector    -> mono.svg  (+ mono-1024.png proof)
#             + color vector           -> color.svg (+ color-1024.png proof)
# Color vectorization: vtracer via the 3.13 sidecar venv (bin/vtracer-convert)
# — the pip wheel segfaults on Python 3.14, NEVER import it from .venv —
# with quantize+per-color-potrace as fallback (recipes/vector-vtracer.md).
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

if [ $# -ne 2 ]; then
  echo "usage: cutout-vector.sh <in.png> <outdir>" >&2
  exit 2
fi
IN="$1"
OUT="$2"
[ -f "$IN" ] || { echo "input not found: $IN" >&2; exit 1; }
mkdir -p "$OUT"

# 1. background removal (recipes/vector-cutout.md)
rembg i "$IN" "$OUT/cutout.png"
[ "$(magick identify -format '%A' "$OUT/cutout.png")" != "Undefined" ] \
  || { echo "FAIL: cutout has no alpha channel" >&2; exit 1; }

# 2. mono vector via potrace (recipes/vector-potrace.md)
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
magick "$OUT/cutout.png" -background white -flatten -colorspace Gray -threshold 50% "$TMP/mono.pgm"
potrace -s -o "$OUT/mono.svg" "$TMP/mono.pgm"

# 3. color vector: vtracer (3.13 sidecar) first, layered-potrace fallback
if "$HOME/sensory-engine/bin/vtracer-convert" "$OUT/cutout.png" "$OUT/color.svg" color; then
  echo "[cutout-vector] color lane: vtracer (.venv313)"
else
  echo "[cutout-vector] color lane: layered-potrace fallback (vtracer unavailable)"
python - "$OUT/cutout.png" "$OUT/color.svg" 8 <<'PYEOF'
import sys, subprocess, tempfile, os
# xml.etree is used only on SVGs potrace just generated locally (trusted);
# use defusedxml instead if inputs are ever untrusted.
import xml.etree.ElementTree as ET
from PIL import Image

SVGNS = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVGNS)

def color_vectorize(inpath, outpath, ncolors=8):
    im = Image.open(inpath).convert("RGBA")
    w, h = im.size
    alpha = im.getchannel("A")
    rgb = Image.alpha_composite(Image.new("RGBA", im.size, (255, 255, 255, 255)), im).convert("RGB")
    q = rgb.quantize(colors=ncolors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()
    qpix = q.load(); apix = alpha.load()
    root = ET.Element(f"{{{SVGNS}}}svg",
                      {"viewBox": f"0 0 {w} {h}", "width": str(w), "height": str(h)})
    layers = []
    for idx in range(ncolors):
        mask = Image.new("1", (w, h), 0)
        mpix = mask.load(); n = 0
        for y in range(h):
            for x in range(w):
                if apix[x, y] >= 128 and qpix[x, y] == idx:
                    mpix[x, y] = 1; n += 1
        if n == 0:
            continue
        r, g, b = pal[3*idx:3*idx+3]
        layers.append((n, f"#{r:02x}{g:02x}{b:02x}", mask))
    layers.sort(key=lambda t: -t[0])  # biggest coverage first (bottom of stack)
    if layers:
        # base layer: full opaque silhouette in dominant color, seals seams
        sil = Image.new("1", (w, h), 0); spix = sil.load()
        for y in range(h):
            for x in range(w):
                if apix[x, y] >= 128:
                    spix[x, y] = 1
        layers.insert(0, (w*h + 1, layers[0][1], sil))
    for n, hexcol, mask in layers:
        with tempfile.TemporaryDirectory() as td:
            pbm = os.path.join(td, "m.pbm"); svg = os.path.join(td, "m.svg")
            mask.point(lambda v: 255 - v*255).convert("L").save(pbm)  # potrace traces black
            subprocess.run(["potrace", "-s", "-o", svg, pbm], check=True)
            tree = ET.parse(svg)
            for g in tree.getroot().findall(f"{{{SVGNS}}}g"):
                g.set("fill", hexcol)
                root.append(g)
    ET.ElementTree(root).write(outpath, xml_declaration=True, encoding="unicode")

color_vectorize(sys.argv[1], sys.argv[2], int(sys.argv[3]))
PYEOF
fi

# 4. optimize both SVGs in place (recipes/vector-svgo.md — viewBox survives svgo 4 default)
svgo -q "$OUT/mono.svg" -o "$OUT/mono.svg"
svgo -q "$OUT/color.svg" -o "$OUT/color.svg"
grep -q 'viewBox=' "$OUT/mono.svg"  || { echo "FAIL: mono.svg lost viewBox" >&2; exit 1; }
grep -q 'viewBox=' "$OUT/color.svg" || { echo "FAIL: color.svg lost viewBox" >&2; exit 1; }

# 5. 1024px PNG proofs
rsvg-convert -w 1024 -o "$OUT/mono-1024.png" "$OUT/mono.svg"
rsvg-convert -w 1024 -o "$OUT/color-1024.png" "$OUT/color.svg"

echo "OK: $OUT/cutout.png $OUT/mono.svg $OUT/color.svg $OUT/mono-1024.png $OUT/color-1024.png"
