# vector-potrace — monochrome SVG from a raster cutout (potrace)

## Purpose
Turn an RGBA cutout (or any raster) into a clean single-color vector SVG: flatten → threshold → bitmap → potrace.

## Verified commands
```bash
source "$HOME/sensory-engine/bin/env.sh"
# 1. flatten alpha onto white, grayscale, hard 50% threshold, write PGM
#    (potrace only reads PBM/PGM/PPM/BMP — never feed it PNG)
magick cutout.png -background white -flatten -colorspace Gray -threshold 50% mono.pgm
# 2. trace to SVG
potrace -s -o mono.svg mono.pgm
# 3. validate + render proof
python -c "import xml.etree.ElementTree as ET; ET.parse('mono.svg')"
rsvg-convert -w 1024 -o mono-1024.png mono.svg
```

## Assertions
- `python -c "import xml.etree.ElementTree as ET; ET.parse('mono.svg')"` exits 0 (well-formed XML).
- `rsvg-convert` exits 0 and the PNG is the requested width (`magick identify -format '%w' mono-1024.png` = 1024).
- Visual: rendered proof shows crisp black shape on white, no background remnants, no speckle.

Verified on the rembg cutout of fixture-logo.png: mono-1024.png is a clean black rounded square with white "SE" knocked out, smooth edges, zero plasma-bg residue.

## Gotchas
- potrace traces BLACK regions. `-threshold 50%` after flatten-on-white maps the red logo body to black — correct here. For a light-on-dark subject add `-negate` before writing the PGM.
- potrace's SVG uses `viewBox="0 0 800.000000 800.000000"` (trailing zeros) and a `<g transform>` wrapping the paths — harmless, and svgo cleans it up (see vector-svgo.md).
- `-s` = SVG backend; default output name is input stem + `.svg`, but pass `-o` explicitly.
- `--turdsize N` (default 2) drops specks smaller than N px — raise to 10-50 for noisy sources.
- Security: `xml.etree` here only parses SVGs that potrace just generated locally, which is safe. If you ever validate SVGs from untrusted sources, use `defusedxml.ElementTree` instead (NOT currently installed in the engine venv) — stdlib XML parsers are XXE/billion-laughs vulnerable.
