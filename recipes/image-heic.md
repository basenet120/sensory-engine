# image-heic

## Purpose
HEIC encode/decode (iPhone photo format). Rule: decode phone photos with heif-convert to PNG BEFORE any other tool touches them — many tools mishandle HEIC orientation/color.

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh
# encode PNG -> HEIC
heif-enc -q 80 in.png -o out.heic
# decode HEIC -> PNG (do this FIRST for any incoming phone photo)
heif-convert out.heic back.png
```

## Verified round-trip (960x640 8-bit PNG)
- PNG 866,292 B → HEIC 281,776 B (q80) → PNG 571,156 B
- `magick identify`: all three report 960x640, 8-bit sRGB. **Dimensions and depth survive.**
- Visual check (Read pixels): gradient and text intact, no artifacts at q80.

## Assertions
- `magick identify -format "%wx%h"` identical for source PNG and decoded PNG.
- Decoded PNG opens and renders correctly (Read pixels).

## Gotchas
- heif-enc output flag is `-o out.heic` (without it, it names the file itself next to the input).
- Real iPhone HEICs may carry EXIF orientation + wide-gamut (Display P3) ICC. heif-convert preserves both into the PNG; run the exif pipeline (recipes/image-exif-forensics.md) afterwards if you need stripped/upright output.
- Multi-image HEICs (bursts/live photos) decode to multiple PNGs named back-1.png, back-2.png, ...
- magick can also read HEIC on this box, but standardize on heif-convert as the first-touch decoder per engine rule.
