# master-podcast-chain — spoken-word cleanup chain

Purpose: one-stop mastering chain for voice recordings: rumble/hum removal →
denoise → click repair → speech leveling → two-pass loudnorm (ALWAYS last).

## Verified commands

Primary chain (RNNoise model):

```bash
# stage 1: cleanup (arnndn model is 48k-trained; resample first)
ffmpeg -hide_banner -y -i in.wav -af \
  "aresample=48000,highpass=f=80,arnndn=m=$RNNN_MODEL,adeclick,speechnorm=e=6.25:r=0.0001:l=1" \
  pre.wav
# stage 2+3: two-pass loudnorm to -16/-1 (see master-loudnorm.md)
ffmpeg -hide_banner -y -i pre.wav -af loudnorm=I=-16:TP=-1.0:LRA=11:print_format=json -f null - 2>&1 | tail -14
ffmpeg -hide_banner -y -i pre.wav -af \
  "loudnorm=I=-16:TP=-1.0:LRA=11:measured_I=<i>:measured_TP=<tp>:measured_LRA=<lra>:measured_thresh=<th>:offset=<off>:linear=true" \
  -ar 48000 out.wav
```

No-model fallback (swap arnndn for afftdn):

```bash
... -af "aresample=48000,highpass=f=80,afftdn=nr=12:nf=-40,adeclick,speechnorm=e=6.25:r=0.0001:l=1" ...
```

## Verification (2026-07-27, fixture-speech.wav deliberately degraded)

Degradation: `sine=f=60,volume=0.12` hum + `anoisesrc=c=white:a=0.045` hiss,
`amix=inputs=3:duration=first:normalize=0` → degraded RMS -20.5 dB.

- Degraded transcript (whisper-cli base.en): 19 words, all correct.
- arnndn chain output: 19 words (count parity PASS: 19 >= 19), but one
  substitution — "can hear" → "can bear". arnndn dulls the /h/ fricative on
  this fixture (consistent across speechnorm e=3/6.25 and with speechnorm
  removed: "can be here").
- afftdn fallback chain output: 19/19 words, EXACT transcript match. On
  clean-ish input the "fallback" beat the primary here.
- Final loudness: output_i -16.00, output_tp -1.00; ebur128 re-measure
  I = -16.0 LUFS. verify_audio: dur=6.14s rms=-15.9dB.

## Gotchas (proven)

- arnndn wants 48 kHz input — `aresample=48000` first (fixture is 16k).
- speechnorm defaults are aggressive; `e=6.25:r=0.0001:l=1` is a gentle
  proven setting. speechnorm is a leveler, not the loudness target —
  loudnorm still goes last.
- On mildly-degraded, already-intelligible audio, arnndn can hurt fricatives;
  reach for arnndn when noise is heavy (see master-denoise.md ladder), and
  afftdn=nr=12:nf=-40 when it's light.
- Whisper input canon: resample chain output back to 16k mono before ASR.
- adeclick reported 0.86% clicked samples on this noisy fixture — it fires
  on noise transients too; harmless here but don't stack it twice.
- Two-pass loudnorm at -16 fell back to dynamic mode (TP headroom, see
  master-loudnorm.md gotcha) yet still measured -16.0/-1.0 exactly.
