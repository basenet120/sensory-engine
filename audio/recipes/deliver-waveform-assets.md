# deliver-waveform-assets — audiowaveform PNG + JSON peaks for wavesurfer.js

Purpose: static waveform imagery and precomputed peak data so web players
render instantly without downloading/decoding the whole audio file.

## PNG (verified 2026-07-27, audiowaveform 1.10.3)
```bash
audiowaveform -i podcast-3ch.wav -o waveform.png \
  --pixels-per-second 100 --width 1000 --height 200 \
  --background-color FFFFFF00 --waveform-color 1a2a6cff
```
- Colors are RRGGBBAA hex, no `#`; FFFFFF00 = transparent background.
- `--pixels-per-second` sets zoom (100 pps → 10.2 s fits ~1022 px);
  `--width` then crops/limits. For a fixed-width overview of arbitrary length
  use `--zoom auto` with `--width`.
- Verified: 1000x200 8-bit sRGB PNG, waveform visibly matches the 3 spoken
  chapters with silence gaps at the known boundaries (Read as image).

## JSON peaks for wavesurfer.js
```bash
audiowaveform -i podcast-3ch.wav -o peaks.json --output-format json -b 8 --pixels-per-second 100
```
Verified structure (10.217 s piper 22050 Hz fixture):
`{version:2, channels:1, sample_rate:22050, samples_per_pixel:220, bits:8,
length:1024, data:[2048 ints]}`
- `data` = interleaved **min,max pairs per pixel**: len(data) == length*channels*2.
- `length` ≈ duration*pps but NOT exactly: samples_per_pixel =
  floor(sample_rate/pps) (220, not 220.5), so 1024 vs 1022 — assert within 1%,
  never exact equality.
- `-b 8` → int8 range; verified min/max = -127..127 (non-empty, signed, both
  polarities present).

## wavesurfer.js loading snippet (v7 API)
```html
<div id="wave"></div>
<script type="module">
import WaveSurfer from 'https://unpkg.com/wavesurfer.js@7/dist/wavesurfer.esm.js'
const p = await (await fetch('peaks.json')).json()
WaveSurfer.create({
  container: '#wave',
  url: 'episode.mp3',
  peaks: [p.data.filter((_, i) => i % 2 === 1).map(v => v / 128)], // max of each min/max pair, normalized -1..1
  duration: p.length * p.samples_per_pixel / p.sample_rate,
})
</script>
```
Key: wavesurfer wants normalized floats; audiowaveform int8 data must be
divided by 128, and passing `peaks` + `duration` skips audio decode entirely
until play.

## Gotchas
- audiowaveform reads wav/mp3/flac/opus directly; NOT m4a/aac — transcode to
  wav first for m4b/aac sources.
- version 2 JSON nests nothing; version 1 (older builds) lacks `channels`.
- 16-bit peaks (`-b 16`) quadruple file size for no visual gain in web players.

Artifacts: $AUDIO_TEST/out-deliver/{waveform.png,peaks.json}
