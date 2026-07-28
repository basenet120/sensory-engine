# deliver-captions — whisper SRT/VTT, three delivery modes (burn-in / mov_text / web)

Purpose: caption a video three ways: hardcoded pixels, player-toggleable
mp4 subtitle track, and web `<track>` captions.

## 0) Transcribe → SRT + VTT (verified 2026-07-27)
`$AUDIO/bin/whisper_to_srt.py` exists and writes BOTH formats:
```bash
"$VENV_AUDIO/bin/python" $AUDIO/bin/whisper_to_srt.py narrated-16k.wav captions
# -> captions.srt + captions.vtt (faster-whisper, CPU int8, vad_filter=True)
```
ASR canon: feed it 16 kHz mono (`ffmpeg -i video.mp4 -vn -ac 1 -ar 16000 ...`).
Verified on the narrated fixture: 1 cue 2.670–9.670 s, text matches the piper
narration ("its ships" = ASR misheard "it ships" — normal small-model noise).

## (a) Burn-in — NO libass/drawtext in this ffmpeg
`-vf subtitles=...` fails ("No such filter"). Proven substitution
($HOME/sensory-engine/recipes/video-subtitles.md): render each cue to a PNG
banner with the image engine, then chained `overlay` gated by `enable=`:
```bash
magick -background 'rgba(0,0,0,0.6)' -fill white -font "$SENSORY_FONT" \
  -pointsize 56 -size 1600x caption:"<cue text>" \
  -bordercolor 'rgba(0,0,0,0.6)' -border 20 cue0.png
ffmpeg -y -i narrated-video.mp4 -i cue0.png -filter_complex \
  "[0:v][1:v]overlay=(W-w)/2:H-h-60:enable='between(t,2.67,9.67)'[v]" \
  -map "[v]" -map 0:a -c:v libx264 -crf 20 -preset veryfast -pix_fmt yuv420p \
  -c:a copy narrated-burned.mp4
```
Multi-cue: input i+1 = cue i, chain [v0]→[v1]→… (see video-subtitles.md).
VERIFIED by extracting the t=5 s frame and Reading it — banner + wrapped white
caption text visible bottom-center.

## (b) mov_text sidecar track (mp4 players / QuickTime / VLC)
```bash
ffmpeg -y -i narrated-video.mp4 -i captions.srt -map 0 -map 1 \
  -c copy -c:s mov_text -metadata:s:s:0 language=eng narrated-movtext.mp4
```
VERIFIED: ffprobe streams = h264 video, aac audio, **mov_text subtitle**.
No re-encode of A/V (`-c copy` + only `-c:s` set).

## (c) Web — .vtt (browsers IGNORE mov_text; `<track>` requires WebVTT)
whisper_to_srt.py already emits it; conversion of an existing srt is just
`ffmpeg -i captions.srt captions.vtt`. File must start with `WEBVTT` and use
`.` not `,` in timestamps (verified header).
```html
<video controls src="narrated-video.mp4">
  <track kind="captions" src="captions.vtt" srclang="en" label="English" default>
</video>
```
(Serve the .vtt same-origin or with CORS; kind=captions + default makes it on
by default.)

## ASS color note (for boxes that DO have libass)
ASS/SSA colors are `&HAABBGGRR` — alpha FIRST (00=opaque, FF=transparent),
then BGR not RGB. E.g. opaque pure red = `&H000000FF`, 50% transparent blue =
`&H80FF0000`. Trips everyone porting hex-RGB values.

## Gotchas
- whisper_to_srt.py exits nonzero in zsh pipelines only if your follow-on shell
  line fails — the script itself printed both paths and "(1 cues, lang=en)".
- mov_text keeps SRT cue timing; ffprobe `-select_streams s` to inspect.
- Burn-in must re-encode video (libx264 crf 20); audio stays `-c:a copy`.

Artifacts: $AUDIO_TEST/out-deliver/{captions.srt,captions.vtt,cue0.png,
narrated-burned.mp4,burned-frame.png,narrated-movtext.mp4}
