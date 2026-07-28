# image-brand-palette

## Purpose
Extract the N dominant colors of an image (brand palette, theming, matching UI to an uploaded logo).

## Verified command
```bash
source $HOME/sensory-engine/bin/env.sh
magick img.png -resize 400x +dither -colors 6 -depth 8 -unique-colors txt:- | grep -o '#[0-9A-F]\{6\}'
```

## Verified result (fixture-logo.png)
```
#22581A  #324436  #9E3F1C  #FF3B30  #39A639  #7A91AC
```
The logo's red **#FF3B30** appears exactly. Colors come out sorted by pixel value, not by dominance.

## Assertions
- Exactly N (6) hex lines emitted, each matching `#[0-9A-F]{6}`.
- A known brand color appears (exact or within small delta).

## Gotchas
- **`-depth 8` is required.** Without it a 16-bit source emits 12-digit hex like `#FFCE3B1D3011` and the grep for 6-digit hex finds nothing.
- `+dither` (dither OFF) before `-colors` — otherwise quantization dithers and unique-colors returns hundreds of colors.
- Output order is NOT by frequency. If you need dominance ranking, use histogram instead:
  `magick img.png -resize 400x +dither -colors 6 -depth 8 -format %c histogram:info:- | sort -rn`
  (each line starts with the pixel count).
- `-resize 400x` first keeps it fast and reduces noise influence; busy backgrounds (like this fixture's plasma) still contribute muddy averages — crop to the logo region first when possible.
