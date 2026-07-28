# web-qr — QR code generation with verified scan-back

## Purpose
Generate scannable QR PNGs for web/print and prove they decode.

## Command (verified 2026-07-26)
```bash
source "$HOME/sensory-engine/bin/env.sh"
qrencode -o qr.png -s 10 -m 4 "https://welcometobase.nyc/sensory-engine"
# -s 10 : 10 px per module; -m 4 : 4-module quiet zone (the spec minimum)
```
Result: 370x370 PNG, 552 B (29-module Version 3 symbol + 2x4 margin modules → (29+8)*10).

## Scan-back verification (zbar NOT installed — use OpenCV from the venv)
`brew list zbar` → "No such keg"; `zbarimg` absent. Verified decoder substitute:
```bash
python3 -c "
import cv2
data, pts, _ = cv2.QRCodeDetector().detectAndDecode(cv2.imread('qr.png'))
assert data == 'https://welcometobase.nyc/sensory-engine'
print('scan-back OK:', data)"
```
Decoded exactly the encoded URL. (venv python 3.14 + opencv; env.sh puts it on PATH.)

## Print sizing rules
- Quiet zone: never below `-m 4` (4 modules each side); trimming it is the #1 print
  scan failure.
- Module size for print: >= 3 mm is a safe wall/poster target; at 300 DPI that is
  ~35 px/module (`-s 35`). Business-card near-scan can go down to ~0.8-1 mm/module.
- Rule of thumb: min scan distance ≈ 10x symbol width; size the symbol for the
  farthest expected scanner.
- Longer URLs → higher QR version → more, smaller modules at the same output size.
  Keep URLs short, add `-l M` (or `-l H` if the code will be overlaid with a logo)
  for error correction.
- Print flat black on white; if placing on brand color, keep contrast high — dark
  modules on light bg only (scanners assume dark-on-light).
- For crisp scaling to arbitrary sizes use SVG output: `qrencode -t SVG -o qr.svg ...`
  then run through svgo.

## Gotchas
- zbar/zbarimg is not on this machine; the OpenCV `QRCodeDetector` decode above is the
  verified scan-back lane.
- Do NOT resize QR PNGs with smoothing filters (blurry modules); regenerate at the
  needed `-s`, or scale with `magick qr.png -filter point -resize 400%`.
