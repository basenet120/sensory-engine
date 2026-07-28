# hear-qc — numeric hearing (loudness, peaks, clipping, silence)

Purpose: judge audio quality from numbers, no playback. Three commands cover it.

## Commands (verified)
```bash
# 1. Broadcast loudness: Integrated LUFS, Loudness Range, True Peak
ffmpeg -i in.wav -af ebur128=peak=true -f null - 2>&1 | grep -A12 'Summary:'

# 2. Sample statistics: RMS, peak, clip indicators, DC offset
ffmpeg -i in.wav -af astats -f null - 2>&1 | grep -E 'RMS level|Peak level|Flat factor|Peak count|DC offset'

# 3. Silence map
ffmpeg -i in.wav -af silencedetect=n=-50dB:d=0.3 -f null - 2>&1 | grep silence_
```

## Measured baseline (2026-07)
| metric | piper-test.wav (3.37 s speech) | musicgen-warm.wav (1.94 s music) |
|---|---|---|
| Integrated I | -17.5 LUFS | -26.6 LUFS |
| LRA | 20.1 LU (unreliable, see below) | 0.0 LU (file too short) |
| True Peak | 0.0 dBFS | -5.9 dBFS |
| astats Peak level | 0.000000 dB | -5.97 dB |
| astats RMS | -17.54 dB | -24.63 dB |
| Flat factor / Peak count | 0.0 / 2 | 0.0 / 2 |
| DC offset | -0.000009 | +0.000011 |
| silencedetect (-50dB, 0.3s) | none | none |

## How to read the numbers
- **Clipping**: True Peak >= -0.1 dBFS combined with astats `Flat factor > 0` or `Peak count`
  in the hundreds+ = real clipping (flat-topped runs). piper's TP of 0.0 dBFS with Peak count 2
  and Flat factor 0 means it *touches* full scale twice but is not clipped — still headroomless:
  normalize (loudnorm I=-16:TP=-1.5 for speech) before encode. Lossy encoders will overshoot
  a 0 dBFS peak into true clipping.
- **Digital silence**: astats RMS of -inf / -120 dB, or silencedetect covering the whole file.
  A noise floor around -60..-90 dB is normal recorded "silence", not digital.
- **DC offset**: |offset| > ~0.01 indicates a broken recording chain; fix with `highpass=f=10`.
  Both fixtures are ~1e-5 = clean.
- **Over-compression**: LRA < 4 LU on real program material (several minutes) = crushed
  dynamics; speech normally 6-15 LU, music 4-12 LU. CAVEATS measured here: LRA needs 3 s
  windows, so files < ~5 s report LRA 0.0 (musicgen-warm), and on very short speech clips the
  first/last part-silent windows inflate LRA (piper's 20.1 LU on 3.4 s is an artifact, not
  dynamics). Only trust LRA on >= 30 s of material.
- **Level targets**: speech delivery -16 LUFS (podcast) / -14 (streaming music), TP <= -1.5 dBFS.
  Loudness normalization is ALWAYS the last step before encode.

## Gotchas
- ebur128 prints per-100ms lines to stderr; only the trailing `Summary:` block matters —
  grep it, or the output floods context.
- astats prints per-channel then Overall; the last block is Overall.
- silencedetect threshold matters: -50dB catches room-tone pauses in TTS as non-silence;
  use -30dB to find editorial gaps, -60dB for near-digital silence.
