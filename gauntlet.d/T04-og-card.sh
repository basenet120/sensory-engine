#!/bin/bash
# T04-og-card.sh <outdir> — OG card lane: render, size, font, crush ratio.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T04-og-card.sh <outdir>}"
mkdir -p "$OUT"

TITLE="Gauntlet Card"
SUBTITLE="Rendered by the sensory engine"
TEMPLATE="$HOME/sensory-engine/assets/templates/og-card.html"
CARD="$OUT/og-card.png"
RAW="$OUT/og-card-raw.png"

# 1) The real pipeline: bin/og-card.sh renders + crushes in place.
"$HOME/sensory-engine/bin/og-card.sh" "$TITLE" "$SUBTITLE" "$CARD"

# 2) Raw (uncrushed) screenshot of the SAME card, for the crush-ratio assert.
#    Same playwright shape as og-card.sh (recipes/web-og-card.md), no crush.
OG_TITLE="$TITLE" OG_SUBTITLE="$SUBTITLE" OG_OUT="$RAW" OG_TEMPLATE="$TEMPLATE" \
python3 - <<'PYEOF'
import html, os, pathlib, tempfile
from playwright.sync_api import sync_playwright
tpl = pathlib.Path(os.environ["OG_TEMPLATE"]).read_text()
page_html = (tpl
    .replace("{{TITLE}}", html.escape(os.environ["OG_TITLE"]))
    .replace("{{SUBTITLE}}", html.escape(os.environ["OG_SUBTITLE"])))
with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as f:
    f.write(page_html); tmp = f.name
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", headless=True)
    page = browser.new_page(viewport={"width": 1200, "height": 630},
                            device_scale_factor=1)
    page.goto("file://" + tmp)
    page.wait_for_load_state("networkidle")
    page.evaluate("document.fonts.ready")
    page.screenshot(path=os.environ["OG_OUT"])
    browser.close()
os.unlink(tmp)
PYEOF

# --- assertions ---
# A. exactly 1200x630 PNG
GEO=$($IM identify -format '%m %wx%h' "$CARD")
[ "$GEO" = "PNG 1200x630" ] || { echo "FAIL: card is '$GEO', expected 'PNG 1200x630'"; exit 2; }

# B. Inter is installed AND the card HTML declares it
# (grep without -q: with pipefail, grep -q's early exit SIGPIPEs fc-list)
fc-list 2>/dev/null | grep -i inter >/dev/null \
  || { echo "FAIL: fc-list finds no Inter font"; exit 3; }
grep -qi 'font-family:[^;]*Inter' "$TEMPLATE" \
  || { echo "FAIL: template $TEMPLATE does not declare font-family Inter"; exit 4; }

# C. crushed card >= 40% smaller than the raw screenshot
RAWSZ=$(stat -f%z "$RAW"); CRSZ=$(stat -f%z "$CARD")
SAVED=$(( (RAWSZ - CRSZ) * 100 / RAWSZ ))
[ "$SAVED" -ge 40 ] || { echo "FAIL: crush saved only ${SAVED}% (raw=$RAWSZ crushed=$CRSZ), need >=40%"; exit 5; }

echo "PROOF: og-card PNG 1200x630, Inter installed+declared, crush ${SAVED}% (raw ${RAWSZ}B -> ${CRSZ}B); artifacts: $CARD $RAW"
exit 0
