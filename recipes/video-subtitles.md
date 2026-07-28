# video-subtitles — transcribe (faster-whisper) → SRT → burn-in

## Purpose
Speech audio → SRT captions → burned (hardcoded) subtitles on video.

## CRITICAL macOS SUBSTITUTION (gotcha)
This Mac's brew ffmpeg 8.1.2 has **no `subtitles` filter (no libass) and no
`drawtext`** — the spec'd `-vf subtitles=out.srt` cannot run ("No such
filter"). Working equivalent, verified end-to-end: render each SRT cue to a
transparent-ish PNG banner with ImageMagick, then chain ffmpeg `overlay`
filters gated by `enable='between(t,start,end)'`. Same visual result
(white text on translucent black bar, bottom-center).

## 1) Transcribe → SRT (verified, venv python)
```python
from faster_whisper import WhisperModel
m = WhisperModel("tiny", compute_type="int8")   # tiny model is pre-cached
segs, info = m.transcribe("fixture-speech.wav")
def ts(t):
    h=int(t//3600); mnt=int(t%3600//60); s=int(t%60); ms=int(round((t-int(t))*1000))
    return f"{h:02d}:{mnt:02d}:{s:02d},{ms:03d}"
blocks = [f"{i}\n{ts(s.start)} --> {ts(s.end)}\n{s.text.strip()}\n"
          for i, s in enumerate(segs, 1)]
open("speech.srt","w").write("\n".join(blocks))
```
Verified output on `$ASSETS_TEST/fixture-speech.wav` — 3 cues:
"The Kingfisher dives at dawn." / "This sentence proves the sensory engine
can hear." / "The Kingfisher returns at dusk." `segments` is a GENERATOR —
iterate once; transcription runs lazily during iteration.

## 2) Mux speech onto a video clip (verified)
```bash
ffmpeg -y -v error -t 8 -i fixture-30s.mp4 -i fixture-speech.wav \
  -map 0:v -map 1:a -c:v libx264 -crf 20 -preset veryfast -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest clip8-speech.mp4
```
(`-shortest` trims to the 6.1s speech; drop it to keep full video length.)

## 3) Burn cues via PNG overlays (verified)
Per cue, render a banner:
```bash
magick -background 'rgba(0,0,0,0.6)' -fill white -font "$SENSORY_FONT" \
  -pointsize 64 -size 1600x caption:"The Kingfisher dives at dawn." \
  -bordercolor 'rgba(0,0,0,0.6)' -border 20 cue0.png
```
Then one overlay per cue, chained:
```bash
ffmpeg -y -v error -i clip8-speech.mp4 -i cue0.png -i cue1.png -i cue2.png \
  -filter_complex "\
[0:v][1:v]overlay=(W-w)/2:H-h-60:enable='between(t,0.0,1.76)'[v0];\
[v0][2:v]overlay=(W-w)/2:H-h-60:enable='between(t,1.76,4.4)'[v1];\
[v1][3:v]overlay=(W-w)/2:H-h-60:enable='between(t,4.4,6.28)'[v2]" \
  -map "[v2]" -map 0:a -c:v libx264 -crf 20 -preset veryfast \
  -pix_fmt yuv420p -c:a copy clip8-subbed.mp4
```
Build the chain programmatically from the SRT (parse `HH:MM:SS,mmm` → float
seconds). See working generator used for verification — it lives inline in
this recipe's history; the pattern is: input i+1 is cue i, label chain
v0→v1→…

## Verification performed (SEE-EDIT-SEE)
Extracted frames at t=0.8s and t=3s from `clip8-subbed.mp4` and read the
pixels: "The Kingfisher dives at dawn." and "This sentence proves the sensory
engine can hear." both crisply legible bottom-center. Contains "kingfisher" ✔.
Outputs in `$ASSETS_TEST/out-video-motion/` (speech.srt, clip8-subbed.mp4,
subbed-frame*.png).

## Gotchas
- `caption:` (not `label:`) wraps text at the given `-size` width — use it so
  long cues wrap instead of overflowing.
- Quote the enable expression; the comma inside `between(t,a,b)` is safe
  INSIDE the quoted filter_complex string (unlike bare select on -vf).
- Timestamp format must be `HH:MM:SS,mmm` (comma, not dot) or players reject
  the SRT.
- For soft subs instead of burned: `-i in.mp4 -i out.srt -c copy -c:s mov_text
  out.mp4` (mov_text muxing works without libass; only BURNING needed the
  substitution).
- WhisperModel("tiny") capitalizes "Kingfisher"; match case-insensitively in
  assertions.

## $FFMPEG_FULL alternative — one-filter burn (verified 2026-07-27)
`bin/ffmpeg-full` (static 8.1.2, installed by `setup.d/15-ffmpeg-full.sh`,
zero brew dylibs) HAS libass, so the original spec'd one-liner works as-is:
```bash
"$FFMPEG_FULL" -y -v error -i clip8-speech.mp4 -vf "subtitles=speech.srt" \
  -c:v libx264 -crf 20 -preset veryfast -pix_fmt yuv420p -c:a copy \
  clip8-subbed.mp4
```
Verified end-to-end: 2-cue SRT burned onto an 8s `fixture-30s.mp4` clip,
frames extracted at t=2s and t=5.5s and Read as pixels — both cues crisply
legible bottom-center with libass outline styling. Guard with
`[ -n "${FFMPEG_FULL:-}" ]` (env.sh only exports it when the binary exists);
the magick-overlay lane above stays the documented fallback.
- The `subtitles=` path is a filter-string arg: escape `:`/`,`/`'` in
  filenames or keep the SRT at a simple path.
