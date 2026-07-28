# master-denoise — the noise-rescue ladder

Purpose: choose the right denoiser for damaged speech. Four rungs, all
benchmarked on the same fixture: a piper sentence (14 content words) +
white noise at measured **8.0 dB SNR** (speech RMS -17.2 dBFS, noise RMS
-25.2 dBFS) with a 1.5 s noise-only tail for honest floor measurement.

Fixture build (anoisesrc `a=` is PEAK; white-noise RMS ~= a/sqrt(3), so
a=0.0951 -> -25.2 dB RMS):

```bash
ffmpeg -y -i clean16k.wav -filter_complex "\
[0:a]apad=pad_dur=1.5[sp];anoisesrc=r=16000:c=white:a=0.0951:d=6.12[nz];\
[sp][nz]amix=inputs=2:duration=shortest:normalize=0[out]" -map "[out]" corrupt.wav
```

## The ladder (verified commands)

```bash
# 1. arnndn (RNNoise) — primary
ffmpeg -y -i corrupt.wav -af "aresample=48000,arnndn=m=$RNNN_MODEL,aresample=16000" out.wav
# 2. afftdn — no-model fallback
ffmpeg -y -i corrupt.wav -af "afftdn=nr=12:nf=-40" out.wav
# 3. noisereduce (venv python, profile = noise-only tail)
"$VENV_AUDIO/bin/python" - <<'EOF'
import soundfile as sf, noisereduce as nr, numpy as np
y, sr = sf.read('corrupt.wav'); noise = y[int(5.2*sr):int(6.0*sr)]
sf.write('out.wav', nr.reduce_noise(y=y, sr=sr, y_noise=noise, stationary=True).astype(np.float32), sr)
EOF
# 4. sox noisered (profile from noise-only slice)
sox corrupt.wav -n trim 5.2 0.8 noiseprof n.prof
sox corrupt.wav -b 16 out.wav noisered n.prof 0.21
```

## Measured ranking on this fixture (2026-07-27)

Noise-tail RMS at 5.1-6.0 s (corrupt baseline -25.24 dB); word recovery via
faster-whisper base.en (int8, vad_filter=True, generator list()'d):

| rank | rung | tail RMS cut | words recovered |
|---|---|---|---|
| 1 | noisereduce (profiled, stationary) | 28.8 dB (-54.07) | 14/14 |
| 2 | arnndn | 28.8 dB (-54.08) | 13/14 ("quietly"->"quite things") |
| 3 | afftdn=nr=12:nf=-40 | 0.6 dB (-25.80) | 14/14 |
| 4 | sox noisered 0.21 | 29.4 dB (-54.68) | 9/14 (speech wrecked) |

Baselines: clean 14/14; corrupt 14/14 (base.en already survives 8 dB SNR —
recovery deltas show DAMAGE from the denoiser more than rescue).

## Gotchas (proven)

- **afftdn nf=-40 did nothing against a -25 dB noise floor** (0.6 dB cut):
  `nf` must sit near the ACTUAL measured floor — measure the tail first and
  set nf ~ that value, else the filter passes the noise through.
- sox noisered at amount 0.21 is the most aggressive AND most destructive
  (9/14 words); it also shortened output 6.120 -> 6.056 s. Last resort only.
- arnndn cuts hard but chews word endings (fricative/coda damage, same
  behavior seen in master-podcast-chain.md); acceptable when noise is worse
  than 8 dB SNR. That was measured with sh.rnnn — bd.rnnn (now the
  `$RNNN_MODEL` default) reduces the damage, see the A/B below.
- noisereduce with a real noise profile is the quality pick when a noise-only
  slice exists; it needs $VENV_AUDIO python, not ffmpeg.
- faster-whisper: transcribe() is a LAZY generator — list() it, and always
  vad_filter=True. First run may hit HF Hub for the model (set HF_TOKEN to
  avoid rate limits).
- anoisesrc amplitude is peak, not RMS — divide targets by sqrt(3) or your
  SNR is ~4.8 dB off (measured: a=0.0549 gave -30.0 dB, not -25.2).

## RNNoise model A/B (2026-07-27) — bd.rnnn is the default

Three GregorR/rnnoise-models weights measured on the T08 calibrated fixture
(deterministic piper render, noise-scale/noise-w 0, length-scale 1.25, 16 kHz
mono, anoisesrc seed 42). Heavy case calibrated exactly as T08: SNR walked
6..-3 dB until the corrupt baseline dropped <=10/14 -> landed at **0 dB SNR,
corrupt baseline 5/14**, noise tail -18.3 dB. Light case = 10 dB SNR variant
(the known sh.rnnn fricative-weakness zone), corrupt baseline 14/14, tail
-28.3 dB. Words via faster-whisper base/int8/VAD; tail cut = corrupt tail RMS
minus denoised tail RMS.

| model | file | heavy words (base 5/14) | heavy tail cut | light words (base 14/14) | light tail cut |
|---|---|---|---|---|---|
| beguiling-drafter | bd.rnnn | **6/14** | 32.1 dB | **14/14** | **30.7 dB** |
| somnolent-hogwash | sh.rnnn | 4/14 (LOSES a word vs baseline) | 32.6 dB | 14/14 | 28.0 dB |
| leavened-quisling | lq.rnnn | 6/14 | 18.7 dB | 13/14 | 15.8 dB |

Verdict: **bd.rnnn wins combined** — >= sh and lq on every word metric, near-max
tail cut on heavy noise, best tail cut on light noise, no fricative word loss.
sh.rnnn actively damaged heavy-noise speech (4/14 vs the 5/14 baseline).
lq.rnnn denoises too gently (18.7/15.8 dB cuts) and dropped a word at 10 dB.
All three live in `audio/assets/models/`; `$RNNN_MODEL` points at bd.rnnn
(audio/bin/env.sh); setup.d/50-audio-brew.sh downloads bd + sh.
