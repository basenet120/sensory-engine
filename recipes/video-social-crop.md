# video-social-crop — 16:9 → 9:16 vertical (Reels/TikTok/Shorts)

## Purpose
Center-crop a 16:9 master to 9:16 vertical at 1080x1920, web-streamable
(faststart), yuv420p for universal playback.

## Verified command
```bash
source "$HOME/sensory-engine/bin/env.sh"
ffmpeg -y -v error -i in.mp4 \
  -vf "crop=ih*9/16:ih,scale=1080:1920:flags=lanczos" \
  -pix_fmt yuv420p -c:v libx264 -crf 20 -preset veryfast \
  -movflags +faststart -c:a aac -b:a 128k out-9x16.mp4
```
Verified on `$ASSETS_TEST/fixture-30s.mp4` →
`$ASSETS_TEST/out-video-motion/social-9x16.mp4`.

## Assertions
```bash
# 1080x1920 + yuv420p
ffprobe -v error -select_streams v:0 \
  -show_entries stream=width,height,pix_fmt -of csv=p=0 out-9x16.mp4
# expect: 1080,1920,yuv420p

# faststart: moov atom must come BEFORE mdat in the file
python3 -c "
d=open('out-9x16.mp4','rb').read()
m,q=d.find(b'moov'),d.find(b'mdat')
print('moov@',m,'mdat@',q); assert 0<=m<q, 'NOT faststart'"
# verified result on fixture: moov@36 mdat@31929
```

## Gotchas
- `crop=ih*9/16:ih` is a CENTER crop; subjects at frame edges get cut. For
  tracked/offset crops add x expression: `crop=ih*9/16:ih:x_offset:0`.
- Without `-pix_fmt yuv420p` some sources yield yuv444/422 which many mobile
  players refuse.
- `-movflags +faststart` does a second pass to relocate moov; on huge files it
  rewrites the whole file at the end of the encode (expect a pause at 100%).
- Checking faststart via `d.find(b'moov')` on the whole file is fine for
  sane sizes; for multi-GB files just check the first 64KB (`head -c 65536`).
