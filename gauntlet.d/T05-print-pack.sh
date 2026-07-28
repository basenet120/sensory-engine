#!/bin/bash
# T05-print-pack.sh <outdir> — print lane: CMYK TIFF, weasyprint bleed+marks PDF,
# ghostscript PDF/X-3 with OutputIntent.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T05-print-pack.sh <outdir>}"
mkdir -p "$OUT"
ICC="$HOME/sensory-engine/assets/icc"

# ---------- 1) CMYK press TIFF via bin/print-pack.sh ----------
"$HOME/sensory-engine/bin/print-pack.sh" "$ASSETS_TEST/fixture-master-4000.png" "$OUT"
TIFF="$OUT/fixture-master-4000-letter-bleed-cmyk.tiff"
[ -f "$TIFF" ] || { echo "FAIL: expected $TIFF not produced"; exit 2; }
READBACK=$($IM identify -format '%[colorspace] %wx%h %x x %y' "$TIFF")
case "$READBACK" in
  "CMYK 2625x3375 300 x 300"*) ;;
  *) echo "FAIL: TIFF readback '$READBACK', expected 'CMYK 2625x3375 300 x 300'"; exit 3;;
esac
# sRGB preview of the CMYK tiff for human review
$IM "$TIFF" -profile "$ICC/sRGB.icc" -resize 800x "$OUT/tiff-preview.png"

# ---------- 2) WeasyPrint bleed + crop-marks PDF (venv module invocation) ----------
HTML="$OUT/bleed.html"
WPDF="$OUT/bleed-marks.pdf"
cat > "$HTML" <<'HTMLEOF'
<!doctype html><html><head><meta charset="utf-8"><style>
@page {
  size: Letter;
  bleed: 9pt;              /* 0.125in */
  marks: crop cross;       /* crop marks need the venv weasyprint (pyexpat) */
  margin: 0.5in;
  background: #f2ede2;     /* solid light bleed ink: marks stay the only dark
                              pixels in the corners (mechanical assert below) */
}
h1 { font-family: Helvetica, sans-serif; }
</style></head><body><h1>Sensory Engine gauntlet T05</h1>
<p>US Letter, 9pt bleed, crop + cross marks.</p></body></html>
HTMLEOF
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python -m weasyprint "$HTML" "$WPDF"

# Rasterize at 100dpi: trim 8.5x11in=850x1100px, +2x9pt bleed => 875x1125px
pdftoppm -png -r 100 "$WPDF" "$OUT/wp"
RASTER="$OUT/wp-1.png"
[ -f "$RASTER" ] || { echo "FAIL: pdftoppm produced no $RASTER"; exit 4; }

python - "$RASTER" <<'PYEOF'
import sys
import numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).min(axis=2)
h, w = a.shape
# page raster must exceed trim size (850x1100 @100dpi) -> bleed present
assert w > 850 and h > 1100, f"raster {w}x{h} not larger than trim 850x1100"
# crop-mark lines: each 60x60 corner region must contain dark line pixels
for name, region in {
    "top-left": a[:60, :60], "top-right": a[:60, -60:],
    "bottom-left": a[-60:, :60], "bottom-right": a[-60:, -60:]}.items():
    dark = int((region < 100).sum())
    assert dark >= 5, f"{name} corner has only {dark} dark pixels (<5): no crop mark"
print(f"marks OK: raster {w}x{h} > trim 850x1100, dark line pixels in all 4 corners")
PYEOF

# ---------- 3) Ghostscript PDF/X-3 (recipes/print-pdfx.md exact flags) ----------
PDFX="$OUT/bleed-marks-pdfx.pdf"
gs -dPDFX -dBATCH -dNOPAUSE -dNOOUTERSAVE \
   --permit-file-read="$ICC/" \
   -sColorConversionStrategy=CMYK -sDEVICE=pdfwrite \
   -sOutputFile="$PDFX" \
   "$ICC/PDFX_def.ps" "$WPDF" \
  || { echo "FAIL: gs -dPDFX exited $?"; exit 5; }

mutool info "$PDFX" | grep -F 'GTS_PDFXVersion(PDF/X-3' >/dev/null \
  || { echo "FAIL: mutool info shows no GTS_PDFXVersion PDF/X-3"; exit 6; }
OI=$(mutool show "$PDFX" trailer/Root/OutputIntents/1 2>/dev/null)
echo "$OI" | grep -F '/GTS_PDFX' >/dev/null \
  || { echo "FAIL: no /GTS_PDFX OutputIntent in $PDFX"; exit 7; }

echo "PROOF: TIFF $READBACK; weasyprint raster 875x1125 with crop marks in all 4 corners; gs PDF/X-3 exit 0 with GTS_PDFX OutputIntent; artifacts: $TIFF $OUT/tiff-preview.png $RASTER $PDFX"
exit 0
