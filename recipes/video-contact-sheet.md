# video-contact-sheet — thumbnail grids with burned timestamps

## Purpose
One glanceable PNG per stretch of video: fixed-interval frames (or scene-cut
frames), 480px tiles, 4x4 grid, yellow HH:MM:SS timestamps on black boxes.

## CRITICAL macOS SUBSTITUTION (gotcha)
The brew ffmpeg 8.1.2 on this Mac is built WITHOUT freetype/libass:
**no `drawtext`, no `subtitles` filter** (`ffmpeg -filters | grep drawtext`
is empty; using it → "No such filter: 'drawtext'"). The spec'd
`drawtext='%{pts\:hms}'` approach cannot run. Working equivalent, verified:
ffmpeg extracts frames → **ImageMagick `-annotate`** burns timestamps →
**`magick montage`** tiles the grid. Capability preserved, tool swapped.

## Fixed-interval sheet — use the script
```bash
"$HOME/sensory-engine/bin/contact-sheet.sh" <video> <out.png> [interval=5]
```
Verified: `contact-sheet.sh $ASSETS_TEST/fixture-30s.mp4 sheet.png 5` →
1952x572 PNG, 6 tiles (30s at 1/5s = 6 frames), timestamps 00:00:00 …
00:00:25 read clearly (pixels inspected).

Core of the script (all verified):
```bash
ffmpeg -y -v error -i "$VIDEO" -vf "fps=1/${INTERVAL},scale=480:-1" "$TMP/f%04d.png"
# frame k (1-based) ≈ (k-1)*INTERVAL seconds
magick "$f" -font "$SENSORY_FONT" -pointsize 26 -fill yellow \
  -undercolor 'rgba(0,0,0,0.6)' -gravity SouthWest -annotate +8+8 " $ts " "$f"
magick montage -font "$SENSORY_FONT" "$TMP"/f*.png -tile 4x4 -geometry +4+4 \
  -background black "$OUT"
```

## Scene-cut variant
```bash
ffmpeg -y -i in.mp4 \
  -vf "select='gt(scene\,0.3)',showinfo,scale=480:-1" \
  -fps_mode vfr /tmp/scene/s%04d.png 2> /tmp/scene.log
# real timestamps of the selected frames:
grep -o 'pts_time:[0-9.]*' /tmp/scene.log
# then annotate each PNG with its pts_time and montage exactly as above.
```
- **Escape the comma**: `gt(scene\,0.3)` inside a double-quoted shell string —
  an unescaped comma splits the filter args and breaks parsing.
- `-fps_mode vfr` is required, else ffmpeg duplicates frames to fill CFR.
- `showinfo` writes `pts_time:` lines to stderr in output order — pair line N
  with file s000N.png to get true timestamps (frame numbering restarts at 1).

Verified: on a synthetic 3-segment hard-cut video, threshold 0.3 selected
exactly the 2 cuts (pts_time 2 and 4). On `fixture-30s.mp4` (continuous test
pattern) thresholds 0.3 and even 0.05 select ZERO frames — correct behavior,
and exactly why the fallback below exists.

### Thresholds
- ~0.1 — slideware / screen recordings / subtle dissolves
- 0.3 — general-purpose default
- 0.4+ — fast-cut content (music videos) to avoid a flood
### Fallback rule
If scene-select returns ZERO frames (static/continuous content) or FLOODS
(hundreds), fall back to the fixed-interval sheet (contact-sheet.sh).

## Legibility limits
- Keep the sheet ≤ ~2000px on the long edge; 4x4 grid of 480px tiles ≈ 1952px
  wide — at the limit already.
- Max 16 tiles/sheet at ~480px each; 26pt timestamps stop being readable if
  tiles shrink much below 400px.
- Long videos: raise the interval or emit SEVERAL sheets (segment with
  `-ss/-t` per sheet). Several sheets always beat one giant one.

## Extra gotchas
- `magick montage` on this Mac errors hard ("unable to read font `'") if it
  can't resolve a default font even when drawing no labels — always pass
  `-font "$SENSORY_FONT"`.
- `fps=1/N` samples at t ≈ 0, N, 2N, …; 30s @ N=5 → 6 frames (not 7): nothing
  is emitted at t=30 (end of stream).

## $FFMPEG_FULL alternative — drawtext in one pass (verified 2026-07-27)
`bin/ffmpeg-full` (static 8.1.2, installed by `setup.d/15-ffmpeg-full.sh`,
zero brew dylibs) HAS drawtext, so timestamps can burn during extraction —
no magick annotate loop needed:
```bash
"$FFMPEG_FULL" -y -v error -i "$VIDEO" \
  -vf "fps=1/${INTERVAL},scale=480:-1,drawtext=fontfile=${SENSORY_FONT}:text='%{pts\\:hms}':x=8:y=h-th-8:fontsize=26:fontcolor=yellow:box=1:boxcolor=black@0.6" \
  "$TMP/f%04d.png"
# then montage exactly as above (magick montage still needs -font).
```
Verified: drawtext render on `fixture-30s.mp4` produced a frame with
"TS 00:00:05.000" burned top-left, Read as pixels, crisply legible.
Gotchas: `%{pts\:hms}` — the `\:` must survive the shell (use `\\:` inside
double quotes); drawtext needs `fontfile=` (a font PATH, `$SENSORY_FONT`),
not a family name. Guard with `[ -n "${FFMPEG_FULL:-}" ]`; the magick
annotate lane above stays the documented fallback.
