# deliver-audiobook — chapter wavs to .m4b with embedded chapters

Purpose: turn a directory of chapter wavs into a chaptered .m4b audiobook that
Apple Books / audiobook players seek by chapter.

## Tool
`$AUDIO/bin/make-audiobook.sh <chapters-dir> <out.m4b>`
Takes every `*.wav` in the dir sorted by name; chapter titles = file basenames.

## Core commands (verified 2026-07-27)
```bash
ffmpeg -y -f concat -safe 0 -i list.txt concat.wav
ffmpeg -y -i concat.wav -i meta.txt -map_chapters 1 -c:a aac_at -b:a 96k -f mp4 out.m4b
```
meta.txt is FFMETADATA1 built from REAL per-file ffprobe durations:
```
;FFMETADATA1
[CHAPTER]
TIMEBASE=1/1000
START=0
END=2972
title=01-intro
...
```

## Verified assertions (3-chapter piper fixture: 2.972 + 3.762 + 3.483 s)
- `ffprobe -show_chapters` returns exactly 3 chapters:
  0–2.972 / 2.972–6.734 / 6.734–10.217 s, titles intact — 0 ms error vs the
  measured wav durations (spec ±200 ms).
- Audio stream codec_name=aac; verify_audio.sh dur=10.217 rms=-15.9 dB.

## Gotchas
- `-f mp4` is MANDATORY: ffmpeg does not infer the mp4 muxer from the .m4b
  extension and errors out ("Unable to choose an output format").
- `-map_chapters 1` pulls chapters from input #1 (the FFMETADATA file); the
  metadata file is a regular `-i` input, not `-i ffmetadata:...`.
- ffprobe shows a second `bin_data` stream — that is the chapter-title timed
  text track the mp4 muxer creates; it is normal, not a defect.
- Chapter END of one = START of next; keep TIMEBASE=1/1000 and integer ms.
- aac_at = Apple AudioToolbox encoder (best AAC on this box; no libfdk).
- If chapters need loudness matching, loudnorm each wav BEFORE concat
  (normalization last-before-encode still holds; encode here is the m4b mux).

Artifacts: $AUDIO_TEST/out-deliver/book.m4b, chapters in
$AUDIO_TEST/out-deliver/book-chapters/.
