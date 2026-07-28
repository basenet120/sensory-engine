# video-loudnorm — EBU R128 loudness normalization for social

## Purpose
Normalize audio to social-platform loudness: I=-14 LUFS, TP=-1.5 dBTP,
LRA=11 (YouTube/Instagram/TikTok ballpark). Two-pass = accurate linear gain;
single-pass = quick but dynamic (may pump).

## Verified two-pass (preferred)
```bash
source "$HOME/sensory-engine/bin/env.sh"
# PASS 1 — measure only (writes nothing)
ffmpeg -hide_banner -i in.wav \
  -af loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json -f null - 2>&1 \
  | sed -n '/{/,/}/p'
# fixture-speech.wav measured: input_i=-20.91 input_tp=-3.24
# input_lra=0.50 input_thresh=-31.06 target_offset=0.96

# PASS 2 — feed the measured values back, force linear gain
ffmpeg -y -v error -i in.wav -af \
"loudnorm=I=-14:TP=-1.5:LRA=11:measured_I=-20.91:measured_TP=-3.24:measured_LRA=0.50:measured_thresh=-31.06:offset=0.96:linear=true" \
  -ar 48000 out.wav
```
For video files: same `-af`, add `-c:v copy` to leave video untouched.

Single-pass (quick, dynamic mode):
`-af loudnorm=I=-14:TP=-1.5:LRA=11` — verified it lands at -14.96 LUFS on the
fixture (dynamic mode is ~1 LU low; fine for drafts).

## Assertion (verified)
Re-measure the OUTPUT; its `input_i` should be ≈ -14:
```bash
ffmpeg -hide_banner -i out.wav \
  -af loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json -f null - 2>&1 \
  | grep -E 'input_i|input_tp'
# verified on fixture-speech.wav: input_i=-14.60, input_tp=-1.49
# accept within ±1 LU of target
```

## Gotchas
- The JSON goes to STDERR — hence `2>&1 | sed -n '/{/,/}/p'`.
- Pass-2 values must be the MEASURED numbers from pass 1 (measured_I etc.),
  not the targets; also carry `offset=` (target_offset from pass 1).
- `linear=true` silently falls back to dynamic if the required gain would
  push TP over the ceiling — check `normalization_type` in output JSON.
- loudnorm internally resamples to 192k; set an explicit output `-ar 48000`
  (or 44100) or files come out at odd rates.
- Very short (<3s) or very-low-LRA clips read a bit off target (integrated
  loudness gating); ±1 LU tolerance is normal — our 6s fixture hit -14.60.
