# music-musicgen — local text-to-music (MusicGen-small, transformers)

## LICENSE WARNING — READ FIRST
MusicGen weights are **CC-BY-NC-4.0: NON-COMMERCIAL ONLY**. Every output gets a
ledger row with `commercial_ok no`. For anything commercial, use the
`music-midi.md` lane instead. Position: short beds/stingers for internal
demos/prototypes only — at ~4x slower than realtime on CPU it is also too slow
for long-form anyway.

## Environment — venv trap
Use **$VENV_TORCH** (transformers 5.14.1). Do NOT use the chatterbox venv — its
transformers 5.2.0 breaks musicgen.

## Verified generation (2026-07-27)

```bash
source $HOME/sensory-engine/audio/bin/env.sh
"$VENV_TORCH/bin/python" - <<'EOF'
import scipy.io.wavfile as wav
from transformers import AutoProcessor, MusicgenForConditionalGeneration
proc = AutoProcessor.from_pretrained("facebook/musicgen-small")
model = MusicgenForConditionalGeneration.from_pretrained("facebook/musicgen-small")
inputs = proc(text=["soft ambient pad, warm, calm"], padding=True, return_tensors="pt")
audio = model.generate(**inputs, max_new_tokens=204, do_sample=True)
sr = model.config.audio_encoder.sampling_rate   # 32000
wav.write("out.wav", sr, audio[0, 0].numpy())
EOF
verify_audio.sh out.wav 3
```

## Token <-> seconds math (32 kHz EnCodec)
~**50 tokens per second** of audio: `max_new_tokens = seconds * 50 + ~4`.
Measured: 204 tokens -> 4.02 s (128640 samples @ 32 kHz).

## Measured timing (M-series CPU, 16 cores)
4.02 s of audio in **17.5 s** generation = **4.3x slower than realtime**
(~23 s wall including model load). Budget accordingly; keep clips <= 10 s.

## Verified assertions
- `verify_audio.sh` -> dur 4.02 s, RMS -23.8 dB (not silence).
- panns top-3 on the pad: **Music 0.761, Ambient music 0.620, New-age 0.222**
  — music-ish labels, no Speech. Use panns as the content sanity gate.

## Gotchas
- transformers logs benign `pad_token_id ... 2048` config warnings — ignore.
- Output is float32; scipy writes float WAV (fine for intermediate; convert to
  16-bit + loudnorm before any delivery).
- panns shells out to wget for assets — already cached in `~/panns_data`, do
  not re-trigger downloads.
- Ledger: model `facebook/musicgen-small`, license `CC-BY-NC-4.0`,
  commercial_ok **no**.
