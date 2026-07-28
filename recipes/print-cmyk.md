# print-cmyk — press-ready CMYK TIFF (US Letter + bleed, 300 DPI)

## Purpose
Turn an sRGB master image into a printer-acceptable CMYK TIFF at true 300 DPI
pixel dimensions for US Letter with 0.125in bleed on every edge.

## Key numbers
- 300 DPI is PIXELS, not metadata. Letter (8.5x11) + 0.125in bleed each side
  = 8.75in x 11.25in = **2625 x 3375 px** at 300 DPI.

## ICC profiles available (assets/icc/, verified 2026-07-27)
Preference order used by bin/print-pack.sh:
1. `ISOcoated_v2_bas.ICC` (FOGRA39) — **PRESENT, default**. basICColor build of
   ISO Coated v2 (FOGRA39L characterization), from Debian main
   `icc-profiles-free_2.4_all.deb` (installed by `setup.d/17-icc-fogra.sh`;
   sha256 `7cdd1a64...73e4fae0`, 1052608 bytes). License: **Zlib** (basICColor
   printing2009 set, DFSG-free, redistributable, commercial-ok). Note: numbers
   differ slightly from ECI's own `ISOcoated_v2_eci.icc` build — same FOGRA39
   characterization data, different vendor build; fine for print-shop
   compliance. eci.org itself serves HTML placeholders for all its zip URLs
   (re-confirmed 2026-07-27), so the Debian deb is the working $0 source.
2. `GenericCMYK.icc` — copy of `/System/Library/ColorSync/Profiles/Generic CMYK Profile.icc` (works)
3. `gs_default_cmyk.icc` — copy of `/opt/homebrew/share/ghostscript/iccprofiles/default_cmyk.icc` (works)

Source profile: `sRGB.icc` — copy of `/System/Library/ColorSync/Profiles/sRGB Profile.icc`.
(IM also has a built-in sRGB, but an explicit file keeps the two-profile form unambiguous.)

## Verified command
```bash
source $HOME/sensory-engine/bin/env.sh
$HOME/sensory-engine/bin/print-pack.sh in.png outdir/
# core of the script:
magick in.png \
  -resize 2625x3375^ -gravity center -extent 2625x3375 \
  -profile $HOME/sensory-engine/assets/icc/sRGB.icc \
  -profile $HOME/sensory-engine/assets/icc/ISOcoated_v2_bas.ICC \
  -density 300 -units PixelsPerInch \
  -compress lzw out.tiff
```
Verified on `$ASSETS_TEST/fixture-master-4000.png` →
`$ASSETS_TEST/out-printdoc/fixture-master-4000-letter-bleed-cmyk.tiff`.

## Assertions
```bash
magick identify -format '%[colorspace] %wx%h %x x %y' out.tiff
# must be: CMYK 2625x3375 300 x 300
```
Visual check: round-trip back to sRGB and Read the pixels:
```bash
magick out.tiff -profile assets/icc/sRGB.icc -resize 800x preview.png
```

## Gotchas
- NEVER use bare `-colorspace CMYK`: it does a naive un-color-managed
  conversion (no rendering intent, no black generation) and printers will
  reject or misprint it. Always the TWO-profile form: `-profile <src-rgb>
  -profile <dest-cmyk>` (first profile assigns, second converts).
- `-resize WxH^` + `-gravity center -extent WxH` = cover-fit with center crop;
  a landscape source gets its sides cropped to fill the portrait bleed box.
- `-density`/`-units` must come AFTER the profile ops in the command line so
  they're set on the output; order used above is verified.
- FOGRA39 unavailable from eci.org programmatically (HTML placeholder served
  for all zip URLs) — the working source is Debian's `icc-profiles-free` deb
  (macOS bsdtar extracts .deb natively: `tar -xf pkg.deb` then
  `tar -xf data.tar.xz`). Generic CMYK Profile.icc remains the macOS fallback.
