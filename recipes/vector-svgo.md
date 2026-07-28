# vector-svgo — SVG optimization (svgo 4)

## Purpose
Shrink SVGs (potrace/vtracer-substitute output, hand exports) without changing the render.

## Verified commands
```bash
source "$HOME/sensory-engine/bin/env.sh"
svgo in.svg -o out.svg
```

## viewBox: CONFIRMED SAFE by default in svgo 4.0.2
`removeViewBox` is **disabled in the svgo 4 default preset** — no config needed. Verified empirically:
- Input (potrace output) had `viewBox="0 0 800.000000 800.000000"`.
- After bare `svgo in.svg -o out.svg`, output kept `viewBox="0 0 800 800"` (normalized, still present).
- Render equivalence: `rsvg-convert -w 512` of input vs output, `magick compare -metric AE` = **0** pixels different.

(In svgo 2.x/3.x removeViewBox was ON by default and had to be disabled; svgo 4 flipped it. If a future upgrade regresses, force it with `svgo --config '{"plugins":[{"name":"preset-default","params":{"overrides":{"removeViewBox":false}}}]}' in.svg -o out.svg`.)

## Measured results
- potrace mono SVG: 1.729 KiB → 1.257 KiB (-27.3%).
- 8-color layered SVG: 105.0 KiB → 91.8 KiB (-12.6%).

## Assertions
```bash
grep -q 'viewBox=' out.svg
python -c "import xml.etree.ElementTree as ET; ET.parse('out.svg')"
# render-identical check
rsvg-convert -w 512 -o a.png in.svg && rsvg-convert -w 512 -o b.png out.svg
magick compare -metric AE a.png b.png null:   # expect 0
```

## Gotchas
- `magick compare` prints the metric to stderr and exits 0 only on identical; capture with `2>&1`.
- svgo also strips potrace's DOCTYPE and comments — fine for web/render use, but metadata is gone.
- svgo prints stats to stdout; use `-q` in scripts.
