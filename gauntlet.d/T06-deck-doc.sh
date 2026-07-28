#!/bin/bash
# T06-deck-doc.sh <outdir> — office lane: pptx (full-bleed + contained slides)
# and docx (6in image), round-tripped through headless LibreOffice -> pdftoppm,
# geometry asserted mechanically per recipes/doc-pptx.md / doc-docx.md.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T06-deck-doc.sh <outdir>}"
mkdir -p "$OUT"
IMG="$ASSETS_TEST/fixture-logo.png"   # 800x800 (aspect 1.0)

[ -n "$SOFFICE" ] || { echo "FAIL: soffice not found"; exit 2; }

# ---------- build ----------
python "$HOME/sensory-engine/bin/make-deck.py" "$IMG" "$OUT/deck.pptx"
python "$HOME/sensory-engine/bin/make-doc.py"  "$IMG" "$OUT/doc.docx"

# ---------- round-trip: soffice (isolated profile) -> pdf -> png ----------
rm -f "$OUT/deck.pdf" "$OUT/doc.pdf" "$OUT"/deck-*.png "$OUT"/doc-*.png
"$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
  --convert-to pdf --outdir "$OUT" "$OUT/deck.pptx"
"$SOFFICE" --headless -env:UserInstallation=file:///tmp/lo-$$ \
  --convert-to pdf --outdir "$OUT" "$OUT/doc.docx"
[ -f "$OUT/deck.pdf" ] || { echo "FAIL: soffice produced no deck.pdf"; exit 3; }
[ -f "$OUT/doc.pdf" ]  || { echo "FAIL: soffice produced no doc.pdf";  exit 4; }

pdftoppm -png -r 80  "$OUT/deck.pdf" "$OUT/deck"   # deck-1.png, deck-2.png
pdftoppm -png -r 100 "$OUT/doc.pdf"  "$OUT/doc"    # doc-1.png

# ---------- mechanical asserts ----------
python - "$OUT" "$IMG" <<'PYEOF'
import sys, glob
import numpy as np
from PIL import Image

out, imgpath = sys.argv[1], sys.argv[2]
with Image.open(imgpath) as im:
    src_ratio = im.size[0] / im.size[1]

def gray(p):
    return np.asarray(Image.open(p).convert("RGB")).min(axis=2).astype(np.int32)

s1 = gray(f"{out}/deck-1.png")
s2 = gray(f"{out}/deck-2.png")
docs = sorted(glob.glob(f"{out}/doc-*.png"))
d1 = gray(docs[0])

# Slide 1 — full bleed: <1% near-white pixels on the 1px page border
edge = np.concatenate([s1[0, :], s1[-1, :], s1[:, 0], s1[:, -1]])
frac = float((edge > 245).mean())
assert frac < 0.01, f"slide1 edge near-white fraction {frac:.4f} >= 1%: not full-bleed"

# Slide 2 — contained image block: bounding box aspect within 2% of source
mask = s2 < 245
rows = np.where(mask.sum(axis=1) > 3)[0]
cols = np.where(mask.sum(axis=0) > 3)[0]
assert len(rows) and len(cols), "slide2: no image block found"
bw, bh = cols[-1] - cols[0] + 1, rows[-1] - rows[0] + 1
r2 = bw / bh
d2 = abs(r2 - src_ratio) / src_ratio
assert d2 < 0.02, f"slide2 block {bw}x{bh} ratio {r2:.4f} vs source {src_ratio:.4f}: {d2*100:.2f}% >= 2%"
# and strictly inside the page (contained, not bleeding)
assert rows[0] > 0 and cols[0] > 0 and rows[-1] < s2.shape[0]-1 and cols[-1] < s2.shape[1]-1, \
    "slide2 block touches the page edge: not contained"

# Doc — image block ~6.0in wide at 100dpi (600px), aspect within 2%.
# Per recipes/doc-docx.md: threshold row dark counts near the image width so
# text lines don't inflate the box (loose thresholds measured 10% false distortion).
mask = d1 < 245
rowc = mask.sum(axis=1)
img_rows = np.where(rowc > 550)[0]
assert len(img_rows), "doc: no rows with >550 non-white px: image block not found"
ih = img_rows[-1] - img_rows[0] + 1
colc = mask[img_rows[0]:img_rows[-1]+1].sum(axis=0)
img_cols = np.where(colc > 0.9 * ih)[0]
iw = img_cols[-1] - img_cols[0] + 1
dw = abs(iw - 600) / 600
assert dw < 0.02, f"doc image width {iw}px vs 600px (6in@100dpi): {dw*100:.2f}% >= 2%"
rr = iw / ih
dr = abs(rr - src_ratio) / src_ratio
assert dr < 0.02, f"doc image {iw}x{ih} ratio {rr:.4f} vs source {src_ratio:.4f}: {dr*100:.2f}% >= 2%"

print(f"PROOF-DATA: slide1 edge white {frac*100:.2f}%<1; slide2 block {bw}x{bh} "
      f"delta {d2*100:.2f}%<2; doc block {iw}x{ih} (6in@100dpi) width delta "
      f"{dw*100:.2f}%<2 aspect delta {dr*100:.2f}%<2")
PYEOF

echo "PROOF: deck slide1 full-bleed, slide2 contained aspect-true, docx image 6in wide aspect-true after soffice round-trip; artifacts: $OUT/deck-1.png $OUT/deck-2.png $OUT/doc-1.png"
exit 0
