# doc-docx — programmatic Word docs with images (python-docx)

## Purpose
Generate .docx (heading + paragraph + image) and verify it renders correctly.

## Verified command
```bash
source $HOME/sensory-engine/bin/env.sh
python $HOME/sensory-engine/bin/make-doc.py in.png out.docx
```
Core API:
```python
from docx import Document
from docx.shared import Inches
doc = Document()
doc.add_heading("Title", level=1)
doc.add_paragraph("...")
doc.add_picture(img_path, width=Inches(6))   # EXACTLY ONE of width/height
doc.save(out)
```

## Round-trip verification (verified on fixture-logo.png 800x800)
```bash
"$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
  --convert-to pdf --outdir . out.docx
pdftoppm -png -r 100 out.pdf pg
```
READ pg-1.png: heading, paragraph, and image all present.
Aspect assertion (numpy bounding box of the image block at 100 DPI):
rendered 600x601 px → ratio 0.9983 vs source 1.0 = 0.17% delta (<2% PASS),
and 600 px @100dpi confirms the 6-inch width.

## Assertions
- `add_picture` block width in the raster = Inches(6) * dpi.
- |rendered w/h − source w/h| / source < 2%.

## Gotchas
- Pass EXACTLY ONE of width=/height= to add_picture — passing both distorts
  the image unless you compute them to match; one alone preserves aspect.
- soffice profile isolation is mandatory for concurrency:
  `-env:UserInstallation=file:///tmp/lo-$$` (parallel instances collide on the
  shared profile lock otherwise). The macOS "Task policy set failed" stderr
  line is harmless noise.
- When measuring the image block in the raster, threshold row/col dark-pixel
  counts near the image width (e.g. >550 of 600) — a loose threshold (>300)
  catches text lines and inflates the box (measured: 10% false distortion).
- Verified sample kept at `$ASSETS_TEST/out-printdoc/test-doc.docx`.
