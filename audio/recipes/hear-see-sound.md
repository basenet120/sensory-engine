# hear-see-sound — visualize audio so Claude can Read it

Purpose: three verified visualizations that turn a sound file into PNGs Readable as images.
All three verified on $AUDIO_TEST/fixture-2speakers.wav; outputs in $AUDIO_TEST/out-hear/.

## 1. sox spectrogram (best default — axes, legend, dBFS scale)
```bash
sox in.wav -n spectrogram -o spec.png -x 1024 -y 513
```
- Log-ish readable layout, time axis in s, freq axis in kHz, dBFS colorbar. 0-8 kHz for 16 kHz
  files, 0-half-samplerate generally. Add `-z 90` for more dynamic range if quiet detail matters.

## 2. ffmpeg spectrum (when sox absent or you want other scales)
```bash
ffmpeg -y -i in.wav -lavfi showspectrumpic=s=1024x512:legend=1 spec.png
```
- legend=1 is mandatory for readability. Bigger file (~1 MB vs sox ~400 KB).

## 3. ffmpeg waveform (amplitude envelope over time)
```bash
ffmpeg -y -i in.wav -lavfi showwavespic=s=1024x300 wave.png
```
- Transparent background, red trace. `audiowaveform -i in.wav -o wave.png -w 1024 -h 300`
  is the alternative with axes.

## What IS readable from these images (verified by actually Reading them)
- **Silence gaps**: the ~0.6 s pause between speakers (4.9-5.5 s) is a hard black column in the
  spectrogram and a flat gap in the waveform — exact to ~0.1 s using the time axis.
- **Speech vs music vs tone texture**: speech shows stacked curved harmonic bands under ~4 kHz
  (pitch contours wobble) with vertical broadband stripes at consonants; a pure tone would be one
  flat horizontal line; music shows steady horizontal note bands.
- **Relative levels / voice character**: speaker 1 (0-4.9 s) has visibly brighter low-frequency
  harmonics and denser waveform amplitude than speaker 2 (5.5-11.3 s); speaker 2's harmonic
  stacks reach higher (to ~4 kHz) with clearer pitch-contour curvature.
- **Bandwidth**: energy stops at 8 kHz -> file is 16 kHz, or low-pass/codec artifacts show as a
  sharp horizontal cutoff.
- **Clipping**: shows as full-height flat-topped waveform blocks and broadband vertical smears.

## What is NOT readable
- Words or phonemes (transcribe for that), exact pitches/notes (use hear-music extractors),
  absolute loudness numbers (use hear-qc ebur128/astats), speaker identity.

## Worked diagnosis (from the fixture, as actually seen)
Spectrogram of fixture-2speakers.wav: two speech regions separated by a clean black gap at
4.9-5.5 s — so this is one file, two takes, no crossfade. Region 1 shows very strong, tightly
spaced harmonics concentrated below 2 kHz at high level (bright yellow) — a fuller, louder
voice, likely recorded hotter. Region 2 has lower overall energy but harmonic combs extending
to ~4 kHz with visible pitch-glide curvature — a different voice with more high-frequency
articulation. Background between words is ~-80 dBFS purple noise, not digital black, so the
takes contain a real (clean) noise floor. Waveform confirms: region 1 denser and taller,
region 2 pulsed with word-level gaps. Conclusion drawn without playback: two distinct
speakers, no clipping, clean edit gap — matches ground truth.

## Gotchas
- sox spectrogram height must be 2^n+1 (513, 257); other values get adjusted.
- showwavespic PNG has alpha; composite on white/black before montage if it looks empty.
- Read the PNG as an image (iron rule 1) — file size alone proves nothing.
