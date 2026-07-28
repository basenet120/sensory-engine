---
name: sensory-see
description: Turn ANY visual/audio media (video, PDF, pptx, docx, HEIC, SVG, audio) into pixels/text Claude can Read. Use whenever you need to look at, inspect, verify, or understand a media file.
---

# sensory-see — convert anything into something you can Read

One command handles every format:

```bash
"$HOME/sensory-engine/bin/see.sh" <file> [outdir]
```

Dispatch: image → ≤1600px copy · PDF → pdftoppm 150dpi pages · pptx/docx/odp →
soffice→pdf→pages · video → 4x4 timestamped contact sheet · audio → faster-whisper
transcript · SVG → 1024px PNG · HEIC → PNG. Then use the Read tool on the outputs.

Rules that keep you honest:
- **Never claim a visual result without Reading rendered pixels.** Decks/docs must
  round-trip through LibreOffice before judging; a PDF is not "seen" until rasterized.
- Contact sheets: ≤ ~2000px long edge, ≤ 4x4 tiles of ~480px. Several sheets beat
  one giant one. Read individual full-res frames when detail matters
  (`ffmpeg -ss <t> -i in.mp4 -frames:v 1 frame.png`).
- Scene-cut sheets: threshold 0.1 slideware / 0.3 default / 0.4+ fast cuts; a
  continuous-motion video can yield ZERO scene frames — fall back to fixed fps.
- Exact text → tesseract at 300dpi (`--oem 1 --psm 3`, TSV gives word coordinates).
- Metadata/provenance → `exiftool -json -g1` (camera, GPS, C2PA/AI markers).
- Details and verified command shapes: `~/sensory-engine/recipes/see-*.md`,
  `video-contact-sheet.md`. Gotchas live in `~/sensory-engine/CAPABILITIES.md`.
