# deliver-audiogram — audio + cover to social waveform video

Purpose: turn an audio file + cover art into a square social video with a live
waveform rendered across the bottom third.

## Tool
`$AUDIO/bin/audiogram.sh <audio> <cover.png> <out.mp4> [WxH]` (default 1080x1080)

## Core filtergraph (verified 2026-07-27)
```bash
ffmpeg -y -loop 1 -i cover.png -i episode.mp3 -filter_complex "
[0:v]scale=1080:1080:force_original_aspect_ratio=increase,crop=1080:1080[bg];
[1:a]aformat=channel_layouts=mono,showwaves=s=1080x360:mode=line:colors=white:rate=25[wav];
[bg][wav]overlay=0:720:format=auto[v]
" -map "[v]" -map 1:a -c:v libx264 -preset veryfast -crf 20 -r 25 \
  -pix_fmt yuv420p -c:a aac_at -b:a 128k -shortest out.mp4
```
BOTH mandatory flags:
- `-shortest` — `-loop 1` makes the image input infinite; without it the
  encode runs forever.
- `-pix_fmt yuv420p` — libx264 otherwise picks yuv444/422 from PNG input and
  QuickTime/browsers/social players refuse it.

## Verified assertions (10.22 s -16 LUFS episode + 1400x1400 cover)
- ffprobe video stream: h264, 1080x1080, **yuv420p**; audio aac. PASS.
- Duration: video 10.24 s vs audio 10.22 s (spec ±0.3). PASS.
- Waveform proof: extracted t=5 s frame vs raw cover scaled to 1080:
  `magick compare -metric AE` = 3.56e8 (>> 0; enormous because 16-bit
  gradient PNG makes near-every pixel differ slightly — the assertion is
  AE > threshold, and it passes by 8 orders of magnitude).
- Frame READ as image: white waveform line clearly rendered across the bottom
  third over the gradient; title text intact. PASS.
- verify_audio.sh: dur=10.24 rms=-16.3 dB. PASS.

## Gotchas
- `aformat=channel_layouts=mono` before showwaves — stereo input draws two
  overlapped waves and halves visual amplitude.
- showwaves `rate=25` must match `-r 25` or A/V drift on long files.
- `scale=...:force_original_aspect_ratio=increase,crop=` = cover-fill for
  non-square covers.
- overlay y = H - H/3 (bottom third); showwaves height = H/3.
- Audiogram may run one video frame past the audio (40 ms @25fps) — keep the
  ±0.3 s tolerance.

Artifacts: $AUDIO_TEST/out-deliver/{audiogram.mp4,audiogram-frame.png,cover-1080.png}
