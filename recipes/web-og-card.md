# web-og-card — 1200x630 Open Graph card renderer

## Purpose
Render a branded OG/social card (1200x630, Inter typography, dark gradient bg,
SE brand red #FF3B30 accent bar + kicker + radial glow) from a title + subtitle,
via headless system Chrome driven by venv playwright, then crush the PNG.

## Command (verified 2026-07-26)
```bash
source "$HOME/sensory-engine/bin/env.sh"
"$HOME/sensory-engine/bin/og-card.sh" \
  "The Kingfisher Dives at Dawn" \
  "A responsive image pipeline that hears, sees, and ships itself." \
  out/og-card.png
```
Template: `$HOME/sensory-engine/assets/templates/og-card.html` with `{{TITLE}}` /
`{{SUBTITLE}}` placeholders (values are html-escaped by the script).

Playwright core (inside og-card.sh):
```python
browser = p.chromium.launch(channel="chrome", headless=True)   # system Chrome; NO playwright browser downloaded
page = browser.new_page(viewport={"width":1200,"height":630}, device_scale_factor=1)
page.goto("file://" + tmp_html)
page.wait_for_load_state("networkidle")
page.evaluate("document.fonts.ready")   # ensure Inter is laid out before screenshot
page.screenshot(path=out)
```
Crush: `pngquant --force --skip-if-larger --quality 70-95` then `oxipng -o 2 --strip safe`.

## Verified results
- Output exactly 1200x630 8-bit sRGB (magick identify).
- Pixels Read: Inter rendered — crisp geometric sans (Inter's double-story 'a',
  open-tail 'g', tight -0.02em tracking on the 84px/800 title), clearly not a
  serif/Times fallback; title and subtitle text exact; red #FF3B30 left bar,
  kicker dot + "SENSORY ENGINE" kicker, bottom-right red glow all present.
- Crush: raw screenshot 251,302 B → 34,179 B = **86% saved** (target ≥40% easily met;
  flat-gradient cards palette-quantize extremely well, 31 colors).

## Gotchas
- Inter lives in ~/Library/Fonts; Chrome sees it via CoreText, so plain
  `font-family: "Inter", sans-serif` works with no @font-face. Headless chromium
  bundled by playwright is NOT installed — `channel="chrome"` is mandatory.
- `html, body { width:1200px; height:630px; overflow:hidden }` + viewport 1200x630 +
  device_scale_factor=1 gives an exact-size screenshot with no scrollbars/clipping.
- Await `document.fonts.ready` before screenshot or the first paint can use a
  fallback font (flaky, timing-dependent).
- pngquant savings depend on color count; photos composited into the card will save
  less — keep the ≥40% target only for flat/gradient designs.
- Script env-passes user strings into python (no shell interpolation into code) and
  html-escapes them, so quotes/ampersands in titles are safe.
