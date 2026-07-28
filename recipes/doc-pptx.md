# doc-pptx — 16:9 decks with full-bleed and contained images (python-pptx)

## Purpose
Generate a 16:9 .pptx with (1) a full-bleed crop-to-fill image slide and
(2) an aspect-preserved centered image slide, and verify the geometry.

## Verified command
```bash
source $HOME/sensory-engine/bin/env.sh
python $HOME/sensory-engine/bin/make-deck.py in.png out.pptx
```

## EMU math (914400 EMU per inch)
```python
prs.slide_width  = Inches(13.333)   # 16:9
prs.slide_height = Inches(7.5)
sw, sh = prs.slide_width, prs.slide_height       # plain EMU ints
# slide 1 — COVER (full-bleed): overflow past edges IS the bleed
scale = max(sw/img_w, sh/img_h)                  # EMU per source pixel
w, h = int(img_w*scale), int(img_h*scale)
left, top = (sw - w)//2, (sh - h)//2             # <= 0 → centered overflow
slide.shapes.add_picture(path, Emu(left), Emu(top), Emu(w), Emu(h))
# slide 2 — CONTAIN: min() instead of max(), inside a 0.75in margin box
```
Use blank layout `prs.slide_layouts[6]` so no placeholder chrome appears.

## Round-trip verification (verified on fixture-master-4000.png 4000x2667)
```bash
"$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
  --convert-to pdf --outdir . out.pptx
pdftoppm -png -r 80 out.pdf pg    # pg-1.png, pg-2.png
```
READ both pages, plus numpy assertions:
- Slide 1: ink edge-to-edge; <1% of edge pixels near-white → no letterboxing. PASS.
- Slide 2: bounding box of non-white block 721x481 px → ratio 1.4990 vs source
  1.4998 = 0.06% delta (<2%); box strictly inside the page (no overflow). PASS.

## Gotchas
- add_picture with BOTH width and height given uses them verbatim — that is
  exactly what makes cover-crop possible, but it means YOU own the aspect
  math; compute w,h from one scale factor or it distorts.
- Negative left/top EMU values are legal and render fine through both
  PowerPoint format and LibreOffice — that's how centered overflow bleed works.
- `Inches()/Emu()` return plain ints (EMU), so `//2` integer math is safe;
  wrap raw ints back in `Emu()` for add_picture for clarity.
- soffice: always isolate the profile (`-env:UserInstallation=file:///tmp/lo-$$`).
- Verified sample kept at `$ASSETS_TEST/out-printdoc/test-deck.pptx`
  (+ deckpg-1.png / deckpg-2.png rasters).
