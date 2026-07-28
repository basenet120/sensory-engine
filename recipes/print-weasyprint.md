# print-weasyprint — HTML → print PDF with bleed + crop marks

## Purpose
Generate a press PDF (US Letter, 9pt bleed, crop + cross marks) from HTML/CSS.

## CRITICAL macOS substitution (verified 2026-07-26)
The brew `weasyprint` CLI (69.0, python 3.14.6) CRASHES whenever
`marks: crop` is used: its bundled pyexpat is broken
(`Symbol not found: _XML_SetAllocTrackerActivationThreshold` vs
/usr/lib/libexpat.1.dylib) and crop marks are drawn via an SVG that needs
expat. `DYLD_LIBRARY_PATH` does not fix it.

WORKING replacement: weasyprint 69.0 pip-installed in the engine venv
($HOME/sensory-engine/.venv — its python 3.14.2 has a healthy pyexpat),
run with brew's pango/gobject libs on the fallback path:

```bash
source $HOME/sensory-engine/bin/env.sh
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python -m weasyprint in.html out.pdf
```
Without DYLD_FALLBACK_LIBRARY_PATH the venv weasyprint fails with
`cannot load library 'libgobject-2.0-0'`.
(The brew CLI is still fine for PDFs WITHOUT marks.)

## Verified CSS
```css
@page {
  size: Letter;
  bleed: 9pt;              /* 0.125in */
  marks: crop cross;       /* corner crop marks + edge cross registration marks */
  margin: 0.5in;
  background: linear-gradient(135deg,#274b8f,#d2306e); /* ink that fills the bleed */
}
```
Put the full-bleed background on `@page` — a background on `html`/`body` only
paints the page content area (inside the margins) and does NOT extend into
the bleed in weasyprint 69.

## Verify
```bash
pdftoppm -png -r 100 out.pdf pg
```
- Raster of the verified test page is 875x1125 px @100dpi = 8.75x11.25in
  (trim + 2x9pt bleed; marks are drawn inside the bleed strip).
- READ the PNG: crop marks visible at all four corners, cross marks at edge
  midpoints, ink edge-to-edge (sampled corner/edge pixels are non-white).
- Verified output kept at `$ASSETS_TEST/out-printdoc/weasyprint-bleed-marks.pdf`.

## Gotchas
- Gradient `@page` backgrounds show a visible seam at the trim line (weasyprint
  paints the bleed strip and the page area as separate gradient boxes). Use a
  solid color for the bleed background, or place a full-bleed <img> sized to
  trim+bleed, when the seam matters.
- `bleed: 9pt` enlarges the PDF MediaBox; TrimBox/BleedBox are set by
  weasyprint automatically — this is what the PDF/X step (recipes/print-pdfx.md)
  consumes.
