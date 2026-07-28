#!/bin/bash
# web-ladder.sh <master> <outdir> [basename]
# Responsive image ladder: WebP 480/960/1600 q80 + JPEG fallbacks (mozcjpeg q78)
# + AVIF hero (1600w only, q55) + snippet.html. Strips EXIF/GPS, auto-orients.
# PNG input additionally gets a crushed hero PNG (pngquant->oxipng).
# SVG input: svgo-optimized copy + simple <img> snippet (no raster ladder).
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

MASTER="${1:?usage: web-ladder.sh <master> <outdir> [basename]}"
OUTDIR="${2:?usage: web-ladder.sh <master> <outdir> [basename]}"
BASE="${3:-$(basename "${MASTER%.*}")}"
mkdir -p "$OUTDIR"

EXT="$(echo "${MASTER##*.}" | tr '[:upper:]' '[:lower:]')"

if [ "$EXT" = "svg" ]; then
  svgo --input "$MASTER" --output "$OUTDIR/$BASE.svg" --multipass >/dev/null
  cat > "$OUTDIR/snippet.html" <<EOF
<img src="$BASE.svg" alt="" loading="lazy" decoding="async">
EOF
  echo "SVG optimized: $OUTDIR/$BASE.svg"
  exit 0
fi

WIDTHS=(480 960 1600)
HERO=1600

for W in "${WIDTHS[@]}"; do
  # WebP q80 (sharp strips metadata by default; --autoOrient applies EXIF rotation)
  sharp -i "$MASTER" -o "$OUTDIR/$BASE-${W}w.webp" -q 80 --autoOrient resize "$W" >/dev/null
  # JPEG fallback via mozcjpeg (only accepts PPM/BMP -> pipe through magick).
  # magick -auto-orient handles rotation; PPM carries no EXIF so output is clean.
  magick "$MASTER" -auto-orient -resize "${W}x" ppm:- \
    | mozcjpeg -quality 78 > "$OUTDIR/$BASE-${W}w.jpg"
done

# AVIF: hero width only (encode is 5-20x slower than WebP; keep JPEG fallback)
sharp -i "$MASTER" -o "$OUTDIR/$BASE-${HERO}w.avif" -q 55 --autoOrient resize "$HERO" >/dev/null

# PNG input: also emit a crushed hero PNG (pngquant lossy palette -> oxipng lossless)
if [ "$EXT" = "png" ]; then
  sharp -i "$MASTER" -o "$OUTDIR/$BASE-${HERO}w.png" --autoOrient resize "$HERO" >/dev/null
  pngquant --force --skip-if-larger --quality 65-90 \
    --output "$OUTDIR/$BASE-${HERO}w.png" "$OUTDIR/$BASE-${HERO}w.png" || true
  oxipng -o 2 --strip safe -q "$OUTDIR/$BASE-${HERO}w.png"
fi

cat > "$OUTDIR/snippet.html" <<EOF
<picture>
  <source type="image/avif"
          srcset="$BASE-${HERO}w.avif ${HERO}w"
          sizes="(max-width: 1600px) 100vw, 1600px">
  <source type="image/webp"
          srcset="$BASE-480w.webp 480w, $BASE-960w.webp 960w, $BASE-${HERO}w.webp ${HERO}w"
          sizes="(max-width: 1600px) 100vw, 1600px">
  <img src="$BASE-960w.jpg"
       srcset="$BASE-480w.jpg 480w, $BASE-960w.jpg 960w, $BASE-${HERO}w.jpg ${HERO}w"
       sizes="(max-width: 1600px) 100vw, 1600px"
       alt="" loading="lazy" decoding="async">
</picture>
EOF

echo "Ladder written to $OUTDIR"
ls -la "$OUTDIR"
