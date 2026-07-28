# master-timepitch — tempo and pitch changes

Purpose: speed up / slow down / pitch-shift audio. Two lanes:
- **atempo (ffmpeg)**: small speed changes on speech, cheap, no pitch change.
- **rubberband CLI**: quality lane for bigger stretches and any pitch shift.
  (This ffmpeg build has NO rubberband filter — the CLI is the only rubberband.)

## Verified commands (2026-07-27)

Small tempo change (speech, 0.5-2.0 per instance; chain atempo twice beyond):

```bash
ffmpeg -y -i in.wav -af atempo=1.25 out.wav   # 1.25x faster, pitch kept
```

Rubberband quality lane:

```bash
rubberband --tempo 1.25 in.wav out.wav   # ratio: >1 = FASTER/shorter
rubberband --pitch 3    in.wav out.wav   # +3 SEMITONES, duration preserved
```

## Assertions (measured)

- `sox -n -b 16 -r 48000 tone440.wav synth 3 sine 440 vol 0.5` (vol for
  headroom, sox clips at default) → `rubberband --pitch 3`:
  aubiopitch mean over 563 voiced frames = **524.02 Hz** vs expected
  440*2^(3/12)=523.25 Hz → 0.15% error (assert +/-3%) — PASS.
  Duration 3.000 s exactly (assert +/-2%) — PASS. rms=-9.1dB verified.
- fixture-speech (6.1336 s) at 1.25x: atempo → 4.9177 s; rubberband
  --tempo 1.25 → 4.9069 s (= 6.1336/1.25). Both ~= expected — PASS.

## Gotchas (proven)

- **Units trap**: rubberband CLI `--pitch` takes SEMITONES (+3 = up a minor
  third). The (absent here) ffmpeg rubberband filter's pitch option took a
  frequency RATIO (1.189 for +3 st) — do not port values blindly between
  the two.
- rubberband `--tempo` is a speed ratio like atempo (>1 shorter), NOT a
  stretch factor. `--tempo 1.25` on 6.13 s → 4.91 s, verified.
- rubberband CLI errors if you pass extra filenames — exactly one input,
  one output.
- atempo drifts slightly (4.9177 vs ideal 4.9069, +0.2%) — fine for speech,
  use rubberband when sample-accurate length matters.
- For pitch verification use `aubiopitch -i f.wav`, average column 2 over
  nonzero frames; leading unvoiced frames report 0.
