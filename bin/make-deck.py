#!/usr/bin/env python
"""make-deck.py <img> <out.pptx>
16:9 deck, two slides:
  1. full-bleed: image scaled to COVER the slide (crop-to-fill, center offset;
     overflow past the edges is the bleed)
  2. aspect-preserved: image CONTAINED and centered with margins
Run with the engine venv python (source bin/env.sh first).
"""
import sys
from pptx import Presentation
from pptx.util import Inches, Emu
from PIL import Image

EMU_PER_INCH = 914400


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: make-deck.py <img> <out.pptx>")
    img_path, out = sys.argv[1], sys.argv[2]

    with Image.open(img_path) as im:
        iw, ih = im.size  # pixels; only the RATIO matters below

    prs = Presentation()
    prs.slide_width = Inches(13.333)   # 16:9
    prs.slide_height = Inches(7.5)
    sw, sh = prs.slide_width, prs.slide_height  # EMU ints
    blank = prs.slide_layouts[6]

    # Slide 1: full-bleed cover. scale = max ratio so BOTH dimensions >= slide.
    s1 = prs.slides.add_slide(blank)
    scale = max(sw / iw, sh / ih)          # EMU per source pixel
    w, h = int(iw * scale), int(ih * scale)
    left, top = (sw - w) // 2, (sh - h) // 2   # <= 0: overflow = bleed
    s1.shapes.add_picture(img_path, Emu(left), Emu(top), Emu(w), Emu(h))

    # Slide 2: contained, centered, with margin.
    s2 = prs.slides.add_slide(blank)
    margin = Inches(0.75)
    aw, ah = sw - 2 * margin, sh - 2 * margin
    scale = min(aw / iw, ah / ih)
    w, h = int(iw * scale), int(ih * scale)
    left, top = (sw - w) // 2, (sh - h) // 2
    s2.shapes.add_picture(img_path, Emu(left), Emu(top), Emu(w), Emu(h))

    prs.save(out)
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
