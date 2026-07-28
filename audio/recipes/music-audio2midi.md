# music-audio2midi — audio -> MIDI transcription (two rungs)

Purpose: recover MIDI from audio via `$AUDIO/bin/audio2midi.py`. Two engines:

| rung | engine | polyphony | venv | measured accuracy (2026-07-27) |
|---|---|---|---|---|
| 1 (default) | `basicpitch` — Spotify basic-pitch | **YES — chords** | `.venv-basicpitch` sidecar (py3.11) | mono scale: 8/8 pitch classes in order (with a few extra ghost notes); 3-chord test: 3/3, 2/3, 3/3 chord pitch classes per bar |
| 2 (fallback) | `pyin` — librosa pyin + onset segmentation | NO — monophonic only | `.venv-audio` (no extra install) | mono scale: 8/8 exact MIDI numbers, zero ghosts; chord test: 0-1/3 pitch classes per bar (FAILS polyphony) |

basic-pitch has no Python 3.14 path — it lives in a uv-managed **Python 3.11**
sidecar at `$AUDIO/.venv-basicpitch` (CoreML backend on arm64; tf-macos only
needed >3.11). Installed by `setup.d/56-basicpitch.sh` (idempotent). The
script shells out to the sidecar's `basic-pitch` CLI — the venv path is
hardcoded in audio2midi.py, nothing in env.sh.

## Verified commands (2026-07-27)

```bash
source $HOME/sensory-engine/audio/bin/env.sh
# default: basicpitch if sidecar exists, else pyin
"$VENV_AUDIO/bin/python" $AUDIO/bin/audio2midi.py in.wav out.mid
"$VENV_AUDIO/bin/python" $AUDIO/bin/audio2midi.py in.wav out.mid --engine pyin --bpm 120
# pyin-only options: --bpm, --fmin/--fmax (Hz), --min-dur (default 0.08 s)
```

## Proven round-trips (fixture loops)

Monophonic (fluidsynth render of `$AUDIO_TEST/midi-cmajor.mid`, verify_audio
ok 10.8 s / RMS -44.7 dB):
- **pyin**: 8 notes `C4 D4 E4 F4 G4 A4 B4 C5` — 8/8 exact MIDI numbers vs
  [60..72], clean.
- **basicpitch**: 12 notes — all 8 scale pitch classes in order, plus 4 ghost
  notes (octave doublings/low harmonics: E5, G2, G#2, extra C5). Expect ghosts;
  pitch-class content is what's reliable.

Polyphonic (mido-composed C-F-G major triads, one 2 s bar each @120 bpm,
fluidsynth render, verify_audio ok 8.8 s / RMS -43.3 dB):
- **basicpitch**: 17 notes; per-bar chord pitch classes recovered:
  C 3/3, F 2/3 (missed the C root), G 3/3 — passes the >=2/3-per-chord
  acceptance. Re-render of recovered MIDI: verify_audio ok (RMS -35.1 dB).
- **pyin on the same file**: 3 notes `C3 F2 G2` — one collapsed (wrong-octave)
  root per chord, 0-1/3 pitch classes per bar. This is the documented
  monophonic limit, not a bug.

## Limits (honest)
- **pyin is monophonic only** — chords collapse to a single f0. Use basicpitch
  for anything polyphonic.
- basicpitch emits ghost notes (octave doublings, low harmonics) and its own
  timing/tempo — `--bpm` does not apply to it. Post-clean in a DAW or filter
  short/low-velocity notes if you need a tight score.
- **No drums/percussion** on either engine — unpitched content has no f0.
- pyin: octave errors possible on reverb-heavy/rich timbres; range C2-C6 by
  default (retune --fmin/--fmax); no beat quantization; ~12 ms resolution;
  slow on long files.
- Sidecar missing? `--engine basicpitch` errors with a pointer to
  `setup.d/56-basicpitch.sh`; the no-flag default silently uses pyin.

## pyin segmentation details
- Onsets: `librosa.onset.onset_detect(units='time', backtrack=True)`; a 0.0 s
  leading onset is normal; a t=0 boundary is inserted if the first onset is
  late. Per segment: median voiced pyin f0 -> `round(hz_to_midi)`; <3 voiced
  frames or <`--min-dur` dropped; identical neighbors with <50 ms gaps merged;
  note ends trimmed to the last voiced frame.
