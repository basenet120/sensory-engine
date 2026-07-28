# hear-music — tempo, key, beats, notes

Purpose: musical analysis of audio. Ground truth used: fluidsynth render of
$AUDIO_TEST/midi-cmajor.mid (120 BPM, 8-note C-major scale C4..C5, ~10.8 s):
```bash
fluidsynth -ni -F cmajor.wav $SOUNDFONT $AUDIO_TEST/midi-cmajor.mid
```
(render RMS is quiet, ~-45 dB — fine for analysis, gain-stage before delivery).

## 1. essentia (primary — $VENV_AUDIO, essentia 2.1b6)
```python
import essentia.standard as es
audio = es.MonoLoader(filename=f, sampleRate=44100)()
bpm, beats, conf, _, _ = es.RhythmExtractor2013(method="multifeature")(audio)
key, scale, strength = es.KeyExtractor()(audio)
```
Verified: **BPM 119.77** (assert 118-122: PASS), conf 3.38 (0-5.32 scale; >3 = reliable),
21 beats; **key C major, strength 0.92** (PASS). MonoLoader wants 44100; it resamples itself.

## 2. librosa fallback ($VENV_AUDIO)
```python
t, _ = librosa.beat.beat_track(y=y, sr=sr)
t = float(np.atleast_1d(t)[0])          # tempo is an ndarray — known trap
# key: chroma_cqt mean -> correlate against Krumhansl major/minor profiles over 12 rotations
```
Verified: raw tempo **60.09 BPM — a half-tempo OCTAVE ERROR** (x2 = 120.18, in range).
ALWAYS octave-check librosa tempo: if t < 90, also consider 2t; assert min(|t-x|,|2t-x|).
Key via chroma+Krumhansl: **C major, corr 0.88** (PASS).

## 3. aubio CLI layer (zero-python)
```bash
aubiotrack cmajor.wav      # beat timestamps, one per line
aubionotes cmajor.wav      # lines: MIDI_note  onset_s  offset_s (monophonic only)
```
Verified: aubiotrack beat spacing 0.4947 s -> **121.3 BPM** (PASS; note it emits nothing for
the first ~1.5 s while locking on). aubionotes on the monophonic render returned exactly
**60 62 64 65 67 69 71 72** = the C-major scale, onsets ~1.0 s apart matching the MIDI —
perfect transcription. (aubioonset emitting t=0.0 for a leading onset is normal.)

## Accuracy ranking (this test)
1. **essentia RhythmExtractor2013 multifeature** — best tempo (119.77, off by 0.2%), plus a
   confidence score; KeyExtractor strong at 0.92. Use it first.
2. **aubio** — tempo within 1.1%, and the only tool giving per-note transcription (monophonic).
3. **librosa** — key fine, tempo needs octave correction. Fallback only.

## Gotchas
- essentia import is slow (~5 s) and spams warnings — send stderr to /dev/null.
- librosa tempo ndarray trap: float(np.atleast_1d(t)[0]).
- aubionotes is monophonic-only; chords will produce garbage — for polyphony stay with
  essentia/librosa chroma-level features.
