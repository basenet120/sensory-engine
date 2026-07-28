# see-ocr — tesseract text + word coordinates

## Purpose
Extract machine text (and word bounding boxes) from raster images. Pair with see-pdf.md at 300 dpi for PDFs.

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh

# Plain text -> out.txt
tesseract in.png out --oem 1 --psm 3

# TSV with word coordinates -> out.tsv
tesseract in.png out --oem 1 --psm 3 tsv
```
- `--oem 1` = LSTM engine, `--psm 3` = full automatic page segmentation (default-ish, good for documents).
- TSV columns: level page_num block_num par_num line_num word_num left top width height conf text (level 5 rows = words; coordinates in pixels of the input image, origin top-left).

## Verified proof (2026-07-26)
Pipeline: weasyprint sentinel PDF -> `pdftoppm -png -r 300` -> tesseract. Assertion passed:
```python
import re
norm = re.sub(r'\s+', ' ', open('out.txt').read())
assert "The obsidian lighthouse blinks twice at midnight." in norm
```
Sample TSV word row (300 dpi page, coords in px):
```
5	1	2	1	1	3	824	660	260	54	96.146774	lighthouse
```

## Assertions
- Sentinel/known text extracts exactly after whitespace normalization (`re.sub(r'\s+', ' ', txt)`).
- Word rows have `level == 5` and `conf > 0` (conf -1 rows are structural, not words).

## Gotchas
- tesseract appends the extension itself: pass `out`, not `out.txt` / `out.tsv`.
- 150 dpi renders OCR fine for large print but drops accuracy on body text — use 300 dpi for OCR, 150 for visual Reading.
- Busy/photographic backgrounds tank accuracy; preprocess with `magick in.png -colorspace gray -normalize pre.png` if needed.
- Only `eng` traineddata is installed.
