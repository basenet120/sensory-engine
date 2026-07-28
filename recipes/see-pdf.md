# see-pdf — rasterize PDFs into pixels Claude can Read

## Purpose
Turn any PDF into per-page PNGs: 150 dpi for visual reading (Read tool), 300 dpi when the pages will be OCR'd (tesseract accuracy needs the extra resolution).

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh

# Visual reading (Read tool): 150 dpi — A4 comes out 1241x1754, under the 2000px downscale threshold
pdftoppm -png -r 150 in.pdf outprefix        # -> outprefix-1.png, outprefix-2.png, ...

# OCR input: 300 dpi — A4 comes out 2481x3508
pdftoppm -png -r 300 in.pdf outprefix-300

# Page range (big PDFs — don't rasterize 200 pages blindly)
pdftoppm -png -r 150 -f 1 -l 5 in.pdf outprefix   # pages 1..5 only
```

## Making a test PDF (verified with weasyprint 69)
```bash
weasyprint page.html out.pdf
# HTML notes: <img src="file:///abs/path.png"> works for local images;
# force page 2 with CSS: .pagebreak { page-break-before: always; }
```
Verified 2026-07-26 on a 2-page weasyprint PDF ($ASSETS_TEST/out-see/sentinel-doc.pdf) containing the sentinel sentence "The obsidian lighthouse blinks twice at midnight." + embedded fixture-logo.png. Page 1 PNG was Read and both the sentence and the image were legible.

## Assertions
- `pdfinfo in.pdf | grep Pages` matches expected page count.
- 150 dpi A4 page is 1241x1754 (`magick identify`); if a page exceeds 2000px on a side (large page sizes), downscale before Reading: `magick p.png -resize 1600x p-small.png`.
- Output files `outprefix-N.png` exist, one per page in range.

## Gotchas
- pdftoppm zero-pads page numbers when the doc has >=10 pages (`outprefix-01.png`) — glob with `outprefix-*.png`, don't hardcode `-1.png`.
- 150 dpi is the sweet spot for the Read tool; 72 dpi makes small text illegible, 300 dpi trips the >2000px downscale rule.
- weasyprint ignores images given as bare relative paths in some contexts — use `file://` absolute URLs.
