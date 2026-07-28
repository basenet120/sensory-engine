# speak-kokoro — quality/naturalness lane at 82M params ($0, offline)

Purpose: noticeably more natural prosody than piper at still-fast local speed.
Pick for final deliverables where the voice quality is heard.

## Verified invocation (API — no CLI; runs in $VENV_AUDIO)
```python
# "$VENV_AUDIO/bin/python" (or plain python3 after env.sh)
import os, soundfile as sf
from kokoro_onnx import Kokoro
M = os.environ['AUDIO'] + '/assets/models/kokoro'
k = Kokoro(M + '/kokoro-v1.0.onnx', M + '/voices-v1.0.bin')
samples, sr = k.create("Your sentence here.", voice="af_sarah",
                       speed=1.0, lang="en-us")
sf.write("out.wav", samples, sr)   # 24000 Hz mono
```
Then `$AUDIO/bin/verify_audio.sh out.wav`.

## Measured speed (M-series, 2026-07)
6.85 s audio in 1.52 s wall = **4.5x realtime** (incl. per-call overhead;
model load ~1 s once per process — reuse the Kokoro object).

## Voices (from voices-v1.0.bin, 40+ total; `k.get_voices()`)
- `af_sarah` — proven house default (US female).
- Also good: `af_heart` (warm US female), `am_michael` (solid US male),
  `bf_emma` (British female). Prefix key: a=US, b=GB, f/m=gender.

## License / ledger
Kokoro-82M: Apache-2.0, commercial_ok=yes.
```
2026-07-27	/abs/path/out.wav	kokoro-onnx	af_sarah	Apache-2.0	yes
```

## When to pick
- Final-quality narration, podcasts, product voiceover: kokoro.
- Raw throughput / drafts / hour-long batches: piper (5.5x vs 4.5x, and much
  lower per-chunk overhead).
- narrate.py: `--engine kokoro --voice af_sarah`.

## Gotchas
- Plain text only, no SSML. `speed=` param is the only prosody knob.
- Output is quieter than piper (~-21 dB RMS observed) — loudnorm last.
- Output 24 kHz; resample to 48k for delivery.
