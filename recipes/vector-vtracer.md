# vector-vtracer — color SVG from a raster cutout

## Status: FIXED via Python 3.13 sidecar venv — use `bin/vtracer-convert`

vtracer 0.6.15's PyO3 wheel **segfaults on CPython 3.14 arm64** (pointer-auth
failure in pyo3 extract_arguments_fastcall; import succeeds, every call crashes —
verified on RGBA/RGB/tiny inputs and all three convert_* entrypoints). The same
wheel runs correctly on CPython 3.13, so it lives in a sidecar venv `.venv313`
(created by `setup.d/25-vtracer313.sh`). NEVER `pip install vtracer` into the
main `.venv` — `setup.d/20-python.sh` actively removes it.

Two extra macOS 26.2 wrinkles, both handled by the setup module:
- brew python@3.13's pip can't bootstrap (its pyexpat wants
  `_XML_SetAllocTrackerActivationThreshold`, missing from /usr/lib/libexpat.1.dylib)
  → the cp313 wheel is cross-installed by the MAIN venv's pip with
  `--python-version 3.13 --target ... --only-binary :all:`; pip never runs under 3.13.
- vtracer emits SVGs with width/height but NO viewBox → the wrapper adds one.

## Verified primary lane
```bash
"$HOME/sensory-engine/bin/vtracer-convert" cutout.png color.svg color
rsvg-convert -w 1024 -o color-1024.png color.svg
magick color-1024.png -background magenta -flatten proof-color.png   # transparency check
```
Verified 2026-07-26 on the rembg cutout of fixture-logo.png: red rounded square +
white "SE", transparent background, valid XML with viewBox, no crash dialogs.
`bin/cutout-vector.sh` uses this lane first and falls back to the substitute below.

## Verified fallback: quantize + per-color potrace layers → merged SVG
Pillow median-cut quantization to N colors; for each color, build a binary mask (opaque pixels only, so transparency survives), trace with `potrace -s`, recolor the traced `<g>`, and stack all groups in one SVG. A full-silhouette base layer in the dominant color is drawn first to seal hairline seams between color layers.

The implementation is embedded in `bin/cutout-vector.sh` (function `colorvec`, pure Python + potrace). Standalone use:
```bash
source "$HOME/sensory-engine/bin/env.sh"
"$HOME/sensory-engine/bin/cutout-vector.sh" in.png outdir/   # writes outdir/color.svg among others
```
Render check:
```bash
rsvg-convert -w 1024 -o color-1024.png color.svg
magick color-1024.png -background magenta -flatten proof-color.png   # transparency check
```

## Assertions
- Output parses as XML and `rsvg-convert` renders it at the requested width.
- Rendered proof on magenta: subject colors correct, background transparent, no seam pinholes.

Verified on the rembg cutout of fixture-logo.png (8 colors): solid red rounded square + white "SE", transparent background preserved in the SVG (untraced regions have no paths), seams sealed by the base layer.

## Gotchas
- vtracer segfault details above — this is the macOS/py3.14 substitution required by engine rule 4.
- Quantized-color masks are pixel-disjoint; potrace curve smoothing leaves sub-pixel gaps between adjacent layers. The dominant-color base silhouette fixes it. Minor color flecks can remain along anti-aliased interior edges — reduce ncolors (6-8 is right for flat logos) to minimize.
- Layers are stacked biggest-coverage first so small details land on top.
- potrace only eats PBM/PGM/PPM/BMP; masks are written as PBM with black = traced region.
- `xml.etree` parses only locally generated potrace output (safe); for untrusted SVGs use defusedxml (not installed in venv).
- Pure-Python pixel loops: ~3-5 s at 800x800; expect ~1 min at 4000px. Acceptable for logo work.
