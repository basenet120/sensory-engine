# master-silence — silence detection and trimming

Purpose: find silent gaps (for chaptering/QC) and strip/compress them
(silenceremove) with proven thresholds.

## Verified commands (2026-07-27)

Test fixture: tone(3s) + silence(2s) + tone(3s), one filter_complex
(anullsrc has no duration option — atrim it):

```bash
ffmpeg -hide_banner -y -filter_complex "\
sine=f=440:d=3:r=48000[a];\
anullsrc=r=48000:cl=mono,atrim=0:2[s];\
sine=f=440:d=3:r=48000[b];\
[a][s][b]concat=n=3:v=0:a=1,volume=-6dB[out]" -map "[out]" tone-sil-tone.wav
```

Detect (log lines on stderr):

```bash
ffmpeg -i in.wav -af silencedetect=noise=-35dB:d=0.4 -f null - 2>&1 | grep silencedetect
```

Remove leading silence + compress internal gaps to 0.5 s:

```bash
ffmpeg -y -i in.wav -af \
  "silenceremove=start_periods=1:start_threshold=-35dB:stop_periods=-1:stop_threshold=-35dB:stop_duration=0.5" \
  out.wav
```

## Assertions (measured)

- silencedetect: silence_start=2.9999, silence_end=5.0001,
  duration=2.0002 — within +/-0.3 of the true 3.0/5.0 — PASS.
- silenceremove output duration 6.5137 s (tones 6 s + kept 0.5 s of the gap;
  assert 6.5 +/- 0.4) — PASS. verify_audio: rms=-28.3dB fixture OK.

## Gotchas (proven)

- silencedetect `d=` is the MINIMUM silence duration reported; gaps shorter
  than d are invisible. -35dB/0.4s is a good speech default; noisy recordings
  need a higher (less negative) threshold or denoise first.
- silenceremove: `start_periods=1` trims ONE leading silence;
  `stop_periods=-1` (negative) means "trim ALL trailing/internal silences
  but KEEP stop_duration seconds of each" — that keep behavior is why the
  output is 6.5 s, not 6.0 s. stop_periods=1 (positive) would only handle
  the first.
- Thresholds accept dB with the `dB` suffix; without a suffix they are
  linear amplitude — always write `-35dB`.
- Detection timestamps are on stderr; `2>&1` before grep.
