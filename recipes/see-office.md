# see-office — pptx/docx/odp/xlsx into pixels via LibreOffice

## Purpose
Convert office documents to PDF with headless LibreOffice, then rasterize with pdftoppm (see see-pdf.md) so Claude can Read the pages.

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh

# ALWAYS isolate the profile ( -env:UserInstallation ) — concurrent soffice instances collide otherwise
"$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
  --convert-to pdf --outdir /path/outdir file.pptx
# -> /path/outdir/file.pdf  (output basename = input basename, extension replaced)

pdftoppm -png -r 150 /path/outdir/file.pdf /path/outdir/file-page
# -> file-page-1.png ...  then Read them
```

## Making a minimal test pptx (verified, venv python-pptx)
```python
from pptx import Presentation
prs = Presentation()
slide = prs.slides.add_slide(prs.slide_layouts[1])   # layout 1 = title + content
slide.shapes.title.text = "Sensory Engine Slide Test"
slide.placeholders[1].text = "The obsidian lighthouse blinks twice at midnight."
prs.save("sentinel.pptx")
```
Verified 2026-07-26: round-tripped $ASSETS_TEST/out-see/sentinel.pptx -> sentinel-pptx.pdf -> sentinel-pptx-150-1.png; Read the PNG — title and sentinel bullet fully legible.

## Assertions
- soffice prints `convert ... -> ....pdf using filter : impress_pdf_Export` (or writer_pdf_Export for docx) on success; check the PDF exists and `pdfinfo` reports >=1 page.
- Rendered page Read shows the expected text.

## Gotchas
- CLOBBER HAZARD (hit during verification): soffice names its output after the input basename. Converting `sentinel.pptx` into a dir already containing an unrelated `sentinel.pdf` silently overwrites it ("Overwriting:" only in stdout). Keep distinct basenames or convert into a fresh outdir and rename.
- Without `-env:UserInstallation=file:///tmp/lo-$$`, a second concurrent soffice silently exits 0 producing nothing.
- "Task policy set failed: 4" on stderr is macOS noise — harmless, ignore.
- soffice does not error on fonts it lacks; it substitutes. Expect layout drift vs PowerPoint, fine for reading content.
- xlsx converts too, but wide sheets truncate at page width — prefer `--convert-to csv` for data reading.
