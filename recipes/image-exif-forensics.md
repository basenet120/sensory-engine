# image-exif-forensics

## Purpose
(a) Read everything a file reveals — camera, GPS, timestamps, software, AI/C2PA provenance markers.
(b) Safely strip metadata for publishing WITHOUT breaking rotation: bake orientation into pixels FIRST, then strip.

## Forensics read (verified)
```bash
source $HOME/sensory-engine/bin/env.sh
exiftool -json -g1 img.jpg          # grouped: IFD0, ExifIFD, GPS, ICC-header, JUMBF/C2PA, XMP...
```
- GPS shows under group `GPS`; camera under `IFD0`/`ExifIFD`.
- AI markers: look for group `JUMBF` (C2PA content credentials), `XMP` keys like `DigitalSourceType` (e.g. trainedAlgorithmicMedia), `Software`/`CreatorTool` naming a generator. Absence proves nothing.

## Safety strip pipeline (verified end-to-end)
Demo setup — plant GPS + sideways orientation in a copy:
```bash
exiftool -overwrite_original -GPSLatitude=40.7 -GPSLatitudeRef=N \
  -GPSLongitude=73.9 -GPSLongitudeRef=W -Orientation#=6 test.jpg
# before: GPS 40°42'N 73°54'W present, Orientation "Rotate 90 CW", pixels 960x640
```
Correct order — **bake rotation FIRST, strip SECOND**:
```bash
magick test.jpg -auto-orient safe.jpg        # or: vips autorot test.jpg safe.jpg (verified, same result)
exiftool -overwrite_original -all= safe.jpg
```
Verified after: `exiftool -GPS:all safe.jpg` → empty; dims 640x960 (portrait); Read pixels confirmed the 90° CW rotation is baked into the image data.

Wrong order (demonstrated): `exiftool -all=` first deletes the Orientation tag while pixels are still landscape 960x640 → image is sideways forever with no tag to fix it.

## Assertions
- `exiftool -GPS:all safe.jpg | wc -l` == 0
- `magick identify -format %wx%h safe.jpg` == rotated dims (640x960 for tag 6 on 960x640) — orientation baked, not lost.

## Gotchas
- `-Orientation#=6` — the `#` writes the raw numeric value; without it exiftool expects the string "Rotate 90 CW".
- `exiftool -all=` also deletes the **ICC profile** — colors shift on wide-gamut images. Re-embed for print/color-managed use (verified):
  `magick safe.jpg -profile "/System/Library/ColorSync/Profiles/sRGB Profile.icc" print.jpg`
  → ProfileDescription "sRGB IEC61966-2.1" confirmed present. (exiftool equivalent: `exiftool "-icc_profile<=profile.icc" safe.jpg`.)
- `-overwrite_original` avoids the `_original` backup litter; omit it during forensics so you keep evidence intact.
- `exiftool -all=` keeps some structural JFIF tags — that's normal, they're not privacy-sensitive.
