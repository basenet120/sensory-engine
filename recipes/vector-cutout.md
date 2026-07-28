# vector-cutout — background removal to transparent PNG (rembg)

## Purpose
Strip the background from a raster logo/photo, producing an RGBA PNG cutout with true transparency. First stage of the cutout→vector pipeline.

## Verified commands
```bash
source "$HOME/sensory-engine/bin/env.sh"
rembg i "$ASSETS_TEST/fixture-logo.png" cutout.png
```

Proof renders (to visually confirm the subject survived and the background is gone):
```bash
# on a checkerboard
magick -size 800x800 pattern:checkerboard -scale 200% cutout.png -composite -resize 800x800 proof-checker.png
# on a flat loud color (easiest to eyeball)
magick cutout.png -background magenta -flatten proof-magenta.png
```

## Assertions
```bash
# alpha channel present ("Blend" or "True" — anything but "Undefined")
[ "$(magick identify -format '%A' cutout.png)" != "Undefined" ]
# corners fully transparent
magick cutout.png -format '%[pixel:p{0,0}]' info:- | grep -Eq 'srgba\(.*,0\)|none'
```
Verified on fixture-logo.png (800x800, red rounded square + white "SE" on busy plasma bg): output 800x800, `%A` = `Blend`, top-left and bottom-right pixels = `srgba(0,0,0,0)`; magenta-flatten proof shows only the SE mark, plasma fully removed.

## Gotchas
- rembg lives in the engine venv (`$HOME/sensory-engine/.venv/bin/rembg`, on PATH after env.sh). u2net model is pre-warmed; first run is still ~2-4 s per image.
- `magick identify -format '%A'` on IM 7.1.2 prints `Blend`, not `True` — assert "not Undefined" rather than a specific string.
- Corner-pixel check assumes the subject is not corner-to-corner; for full-bleed subjects check alpha histogram instead: `magick cutout.png -alpha extract -format '%[fx:minima]' info:` (0 means some fully-transparent pixels exist).
