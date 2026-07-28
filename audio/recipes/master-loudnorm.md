# master-loudnorm — two-pass EBU R128 loudness normalization

Purpose: hit a delivery loudness target (LUFS) exactly, without the pumping
artifacts of one-pass loudnorm. **One-pass loudnorm = dynamic mode** (a live
compressor riding gain) — never ship it. Always two-pass.

Loudness normalization is ALWAYS the last step before encode.

## Targets

| Target | I (LUFS) | TP (dBTP) | Use |
|---|---|---|---|
| Podcast (Apple) | -16 | -1.0 | spoken word delivery |
| Streaming (Spotify/YouTube) | -14 | -1.0 | music/video platforms |
| EBU R128 broadcast | -23 | -1.0 (spec allows -1 dBTP) | broadcast |

## Verified commands

Pass 1 — measure (JSON lands on **stderr**; `-f null -`):

```bash
ffmpeg -hide_banner -y -i in.wav \
  -af loudnorm=I=-16:TP=-1.0:LRA=11:print_format=json -f null - 2>&1 | tail -14
```

Parse `input_i input_tp input_lra input_thresh target_offset` from the JSON.

Pass 2 — apply measured values, force linear, explicit output rate
(loudnorm internally upsamples to 192k; always pin `-ar 48000` for delivery):

```bash
ffmpeg -hide_banner -y -i in.wav \
  -af "loudnorm=I=-16:TP=-1.0:LRA=11:measured_I=-20.91:measured_TP=-3.24:\
measured_LRA=0.50:measured_thresh=-31.06:offset=0.16:linear=true:print_format=json" \
  -ar 48000 out.wav
```

## Assertions (all measured on fixture-speech.wav, 2026-07-27)

- Re-measure with `ffmpeg -i out.wav -af ebur128=peak=true -f null -`:
  I = -16.0 LUFS (assert in [-17,-15]) — PASS; True peak = -1.0 dBFS
  (assert <= -1.0) — PASS.
- verify_audio.sh: dur=6.13s rms=-16.1dB — PASS.

## Gotchas (proven)

- **Linear fallback**: pass 2 on this fixture reported
  `normalization_type: dynamic` DESPITE `linear=true`. Reason: required gain
  = target_I - input_i = -16 - (-20.91) = +4.91 dB, and input_tp -3.24 + 4.91
  = +1.67 dBTP > TP target -1.0, so a pure linear gain cannot satisfy TP and
  loudnorm silently falls back to dynamic. It still hit -16.0/-1.0 on this
  short speech clip, but on music the dynamic fallback pumps. Same fixture at
  I=-23 reports `normalization_type: linear` (gain -2.09 dB, TP headroom OK).
  Fix when you must stay linear at a hot target: pre-limit
  (`alimiter=limit=-2dB` or reduce peaks upstream) so
  `input_tp + (I - input_i) <= TP`, then re-run BOTH passes on the limited
  file.
- Fallback also happens when `measured_LRA > LRA` target — check the JSON,
  never assume.
- **Fallback also happens when `measured_LRA == 0.00`** (discovered in gauntlet
  T02): perfectly steady program material — synthetic noise, constant tones —
  always falls back to dynamic regardless of TP headroom. If you need linear on
  synthetic fixtures, introduce a level variation (e.g. a stepped level change)
  so LRA is nonzero.
- Pass-1 JSON is on stderr; `2>&1` before piping.
- One-pass (no measured_*) is always dynamic mode. Two-pass or nothing.
