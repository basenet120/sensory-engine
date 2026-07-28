# deliver-podcast — voice wav to shippable podcast episode (mp3 + chapters + tags + cover + RSS)

Purpose: one command from raw voice recording to a distributable podcast
episode: cleaned, -16 LUFS, ID3v2 chapters, cover art, valid RSS.

## Tool
`$AUDIO/bin/podcast-pack.sh <voice.wav> <title> <outdir> [chapters.tsv]`
chapters.tsv = tab-separated `start_seconds<TAB>chapter title`, sorted.
Outputs `<outdir>/{episode.mp3,cover.png,feed.xml}`.

## Chain (each stage verified 2026-07-27 on a 3-chapter piper narration,
## known boundaries 0 / 2.972 / 6.734 s, total 10.217 s)
1. Clean: `aresample=48000,pan=mono|c0=c0,highpass=f=80,arnndn=m=$RNNN_MODEL`
2. Loudness: TWO-PASS loudnorm I=-16 TP=-1.5 LRA=11 — pass 1 print_format=json,
   parse input_i/input_tp/input_lra/input_thresh, pass 2 with measured_* and
   `linear=true`, then aresample=44100 (loudnorm upsamples to 192k internally).
   Loudness normalization is the LAST processing step before encode.
3. Encode: `lame -V2` (VBR ~190 kbps).
4. Chapters: **mutagen** CHAP + CTOC. ffmpeg CANNOT write ID3 chapters — it
   accepts `-map_metadata`/metadata files and silently drops the chapters.
   CHAP frames take ms start/end + a TIT2 sub-frame; CTOC needs
   TOP_LEVEL|ORDERED flags and the child ids, or Apple Podcasts ignores CHAPs.
5. Tags/cover: cover via image engine
   `magick -size 1400x1400 gradient:'#1a2a6c'-'#b21f1f' -font $SENSORY_FONT -pointsize 96 -fill white -gravity center -annotate +0+0 "<title>"`
   then `eyeD3 --title --artist --add-image cover.png:FRONT_COVER episode.mp3`.
6. RSS: feedgen with `fg.load_extension("podcast")` — channel title/link/
   description/language + itunes author/category/image/explicit; entry with
   `fe.enclosure(url, str(bytes), "audio/mpeg")` (length must be file size).

## Verified assertions (actual readback numbers)
- ebur128 Integrated: **-16.3 LUFS** (10 s program; linear=true trades exact
  target for no dynamics distortion — expect ±0.5 on short files).
- verify_audio.sh: dur=10.22 s rms=-16.2 dB.
- CHAP readback via `mutagen.id3.ID3(mp3).getall("CHAP")`:
  chp0 0–2972, chp1 2972–6734, chp2 6734–10220 ms — all within ±200 ms of the
  known boundaries (last end differs 3 ms because it clamps to mp3 duration).
- CTOC children ['chp0','chp1','chp2']; TIT2/TPE1 set; APIC present (63,616 B,
  1400x1400 PNG); cover Read as image — title text renders.
- feed.xml parsed with xml.etree: channel title/link/description/language,
  itunes:author, itunes:category, item enclosure url/length(173833)/type all
  present.

## Gotchas
- Verify chapters by READING BACK CHAP frames, never by trusting the writer.
- eyeD3 image syntax is `path:FRONT_COVER` (colon-separated, enum name).
- feedgen: `fg.load_extension("podcast")` before touching `fg.podcast.*`;
  enclosure length is a string.
- magick `-annotate` needs the text sanitized (script strips shell-risky chars
  for the drawn text only; real title still goes into tags/RSS).
- ffmpeg's ebur128 summary: parse the line after "Integrated loudness:".

Artifacts: $AUDIO_TEST/out-deliver/podcast-pack/, fixture
$AUDIO_TEST/out-deliver/podcast-3ch.wav (+ ch1/ch2/ch3.wav, chapters.tsv).
