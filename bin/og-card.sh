#!/bin/bash
# og-card.sh <title> <subtitle> <out.png>
# Renders assets/templates/og-card.html (Inter, gradient bg, #FF3B30 accent) to a
# 1200x630 PNG via playwright + system Chrome, then crushes with pngquant->oxipng.
set -euo pipefail
source "$HOME/sensory-engine/bin/env.sh"

TITLE="${1:?usage: og-card.sh <title> <subtitle> <out.png>}"
SUBTITLE="${2:?usage: og-card.sh <title> <subtitle> <out.png>}"
OUT="${3:?usage: og-card.sh <title> <subtitle> <out.png>}"
TEMPLATE="$HOME/sensory-engine/assets/templates/og-card.html"

OG_TITLE="$TITLE" OG_SUBTITLE="$SUBTITLE" OG_OUT="$OUT" OG_TEMPLATE="$TEMPLATE" \
python3 - <<'PYEOF'
import html, os, pathlib, tempfile
from playwright.sync_api import sync_playwright

tpl = pathlib.Path(os.environ["OG_TEMPLATE"]).read_text()
page_html = (tpl
    .replace("{{TITLE}}", html.escape(os.environ["OG_TITLE"]))
    .replace("{{SUBTITLE}}", html.escape(os.environ["OG_SUBTITLE"])))

with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False) as f:
    f.write(page_html)
    tmp = f.name

out = os.environ["OG_OUT"]
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", headless=True)
    page = browser.new_page(viewport={"width": 1200, "height": 630},
                            device_scale_factor=1)
    page.goto("file://" + tmp)
    page.wait_for_load_state("networkidle")
    page.evaluate("document.fonts.ready")
    page.screenshot(path=out)
    browser.close()
os.unlink(tmp)
print("raw bytes:", os.path.getsize(out))
PYEOF

RAW=$(stat -f%z "$OUT")
pngquant --force --skip-if-larger --quality 70-95 --output "$OUT" "$OUT" || true
oxipng -o 2 --strip safe -q "$OUT"
CRUSHED=$(stat -f%z "$OUT")
echo "crushed: $CRUSHED bytes (saved $(( (RAW-CRUSHED)*100/RAW ))% of $RAW)"
