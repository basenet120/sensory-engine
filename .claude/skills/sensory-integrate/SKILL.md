---
name: sensory-integrate
description: Put imagery into finished deliverables — responsive web image ladders, OG/social cards, favicons, Word docs, PowerPoint decks, print-ready CMYK/PDF-X with bleed, QR codes. Use when producing design output, not just editing an image.
---

# sensory-integrate — imagery → shipped deliverables

Source `. "$HOME/sensory-engine/bin/env.sh"` first.

| Deliverable | Command | Verified recipe |
|---|---|---|
| Responsive web images | `bin/web-ladder.sh master.png outdir/` — 480/960/1600 WebP+JPEG, AVIF hero only, EXIF/GPS stripped, srcset snippet | `web-ladder.md` |
| OG/social card 1200x630 | `bin/og-card.sh "Title" "Subtitle" out.png` (Inter, Playwright on system Chrome) | `web-og-card.md` |
| Favicon set | sharp/magick fallback set (realfavicon is broken under Node 26) | `web-favicon.md` |
| Word doc with image | `bin/make-doc.py img out.docx` — `width=Inches(6)`, pass exactly ONE dimension | `doc-docx.md` |
| Deck with full-bleed image | `bin/make-deck.py img out.pptx` — crop-to-fill EMU math | `doc-pptx.md` |
| Print-ready CMYK | `bin/print-pack.sh in.png outdir/` — 300 DPI is PIXELS (Letter+bleed = 2625x3375), two-profile chain, NEVER bare `-colorspace CMYK` | `print-cmyk.md` |
| Bleed + crop marks PDF | WeasyPrint `@page { bleed: 9pt; marks: crop cross }` — run as venv module with `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib` (brew CLI crashes) | `print-weasyprint.md` |
| PDF/X for printers | `gs -dPDFX` with the EDITED `assets/icc/PDFX_def.ps` + `--permit-file-read` | `print-pdfx.md` |
| Print QR | `qrencode -s 10 -m 4`; scan-back check via venv cv2 | `web-qr.md` |

**Iron rule: round-trip everything.** pptx/docx → soffice → pdftoppm → Read.
PDF → pdftoppm → Read. Web → screenshot → Read. Ship nothing unseen.
FOGRA39 is NOT downloadable from eci.org anymore — the verified fallbacks are
macOS `Generic CMYK Profile.icc` (preferred) and ghostscript `default_cmyk.icc`.
