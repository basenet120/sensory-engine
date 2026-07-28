# web-ladder — responsive image derivative ladder from one master

## Purpose
From a single master image, generate a web-ready srcset ladder: WebP 480/960/1600w (q80),
JPEG fallbacks at the same widths (mozcjpeg q78), one AVIF at the hero width only (q55),
plus a ready-to-paste `<picture>` snippet. Every derivative is auto-oriented and stripped
of EXIF/GPS. PNG masters also get a crushed hero PNG (pngquant→oxipng). SVG input is
routed to svgo instead of the raster ladder.

## Command (verified 2026-07-26 on fixture-master-4000.png, 4000x2667 16-bit PNG)
```bash
source "$HOME/sensory-engine/bin/env.sh"
"$HOME/sensory-engine/bin/web-ladder.sh" "$ASSETS_TEST/fixture-master-4000.png" out/ hero
```
Runtime: ~8s on the 4000px 61MB master (most of it the sharp PNG decode + AVIF encode).

Core verified commands inside the script:
```bash
# WebP (sharp strips all metadata by default; --autoOrient bakes in EXIF rotation)
sharp -i master.png -o out/hero-480w.webp -q 80 --autoOrient resize 480

# JPEG fallback — mozcjpeg accepts ONLY PPM/BMP, so pipe via magick.
# PPM carries no EXIF, so the JPEG is metadata-clean by construction.
magick master.png -auto-orient -resize 480x ppm:- | mozcjpeg -quality 78 > out/hero-480w.jpg

# AVIF hero only (encode measured ~0.8s vs ~0.1s for same-size JPEG; scales 5-20x worse
# on large/complex sources — never encode the whole ladder to AVIF)
sharp -i master.png -o out/hero-1600w.avif -q 55 --autoOrient resize 1600

# PNG master → crushed hero PNG
pngquant --force --skip-if-larger --quality 65-90 --output hero-1600w.png hero-1600w.png
oxipng -o 2 --strip safe -q hero-1600w.png

# SVG input
svgo --input in.svg --output out/name.svg --multipass
```

## Verified results on fixture-master-4000.png
- Exact widths: 480x320, 960x640, 1600x1067 in both .webp and .jpg; avif 1600x1067.
- Bytes: original 64,453,677 → total derivatives 432,224 (0.7% of master). Assertion total<original passes.
- `exiftool -q -q -GPS:all -EXIF:all out/*` → zero lines on every derivative.
- Orientation+GPS torture test: JPEG with Orientation=6 + GPS lat/lon → outputs are
  correctly rotated (480x720 portrait) and `exiftool -GPS:all -Orientation` returns nothing.
- SVG path: comments removed, rect collapsed to path, plain `<img>` snippet emitted.

## Assertions to check after any run
```bash
magick identify -format "%f %wx%h\n" out/*-*w.*        # widths exactly 480/960/1600
exiftool -q -q -GPS:all -EXIF:all out/* | wc -l         # must be 0
# total derivative bytes < master bytes
```

## Gotchas
- mozcjpeg rejects PNG/JPEG input ("Unsupported input"); always `magick ... ppm:- |`.
- Bare `convert` is IM6-speak; always `magick`.
- sharp-cli strips metadata by default — do NOT pass `-m/--withMetadata` or EXIF/GPS survives.
- `--autoOrient` (sharp) / `-auto-orient` (magick) must be applied BEFORE resize logic so
  portrait masters get the portrait widths; both tools handle this ordering internally.
- AVIF is emitted for the hero width only; browsers fall back through the `<picture>`
  source order avif → webp → jpg, so the JPEG fallback must always exist.
- pngquant `--skip-if-larger` can exit non-zero when it skips; the script `|| true`s it and
  oxipng still runs (lossless), so the PNG is never worse than sharp's output.
- 16-bit masters are fine; all derivatives come out 8-bit sRGB.
