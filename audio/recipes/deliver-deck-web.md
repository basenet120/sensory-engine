# deliver-deck-web — audio in PowerPoint decks and on the web

## A) Audio in a .pptx (verified 2026-07-27)
python-pptx has **NO add_audio API**. The verified trick: `add_movie` with an
audio mime type and a poster image:
```python
# use $HOME/sensory-engine/.venv/bin/python (has python-pptx; the audio venv does NOT)
from pptx import Presentation
from pptx.util import Inches
prs = Presentation()
slide = prs.slides.add_slide(prs.slide_layouts[6])
slide.shapes.add_movie("narration-128k.mp3", Inches(3.5), Inches(2.5),
                       Inches(3), Inches(3),
                       poster_frame_image="cover.png", mime_type="audio/mpeg")
prs.save("deck-audio.pptx")
```
- ALWAYS pass `poster_frame_image` — without it the shape renders as a black
  rectangle.
- Verified embed: `unzip -l deck-audio.pptx` shows `ppt/media/media1.mp3`
  (165,092 B) + `ppt/media/image1.png` (the poster).
- Round-trip proof: `soffice --headless --convert-to pdf deck-audio.pptx` →
  `magick -density 100 "deck-audio.pdf[0]" -background white -flatten page.png`
  → page READ as image: cover poster visible center-slide, title text intact.
- zsh gotcha: quote `"file.pdf[0]"` or zsh eats the brackets ("no matches found").

## B) Web audio formats (all encodes verified on the same 10.22 s mono narration)
| encode | command | size | measured rate |
|---|---|---|---|
| mp3 128k CBR | `lame -b 128 in.wav out.mp3` | 165,092 B | ~129 kbps |
| aac (m4a) | `ffmpeg -i in.wav -c:a aac_at -b:a 128k out.m4a` | 84,558 B | ~66 kbps |
| opus 96k | `opusenc --bitrate 96 in.wav out.opus` | 152,844 B | ~120 kbps |

Findings worth remembering:
- **aac_at clamps the bitrate for mono** — asked for 128k, delivered ~66 kbps
  (per-channel cap). Fine for voice; force stereo first if you truly need 128k.
- opusenc `--bitrate 96` on this build landed ~120 kbps actual (VBR overshoot
  on speech + ogg overhead on a short file); for voice 64k opus is transparent:
  use `--bitrate 64 --downmix-mono`.
- Primary web pair: mp3 (universal) + m4a (aac_at, best quality/byte here).
  Opus optional: Safari only fully supports ogg/opus in `<audio>` since 18.4.

Snippet (order matters — browser takes the first source it can play):
```html
<audio controls preload="metadata">
  <source src="narration-96k.opus" type="audio/ogg; codecs=opus">
  <source src="narration-128k.m4a" type="audio/mp4">
  <source src="narration-128k.mp3" type="audio/mpeg">
</audio>
```

All three verified decodable: verify_audio.sh dur≈10.22 rms≈-16 dB each.

Artifacts: $AUDIO_TEST/out-deliver/{deck-audio.pptx,deck-audio.pdf,deck-page.png,
narration-96k.opus,narration-128k.m4a,narration-128k.mp3}
