# speak-piper — local TTS workhorse (fastest, $0, offline)

Purpose: default engine for any narration where speed matters more than maximum
naturalness. Fully offline, deterministic, no keys.

## Verified command
```bash
source $HOME/sensory-engine/audio/bin/env.sh
echo "Your sentence here." | piper \
  -m $AUDIO/assets/models/piper/en_US-ljspeech-high.onnx \
  -f out.wav
$AUDIO/bin/verify_audio.sh out.wav
```
- Input: stdin text (plain text only, no SSML).
- Output: 22050 Hz mono s16 WAV. Resample to 48k for delivery:
  `ffmpeg -i out.wav -ar 48000 -ac 1 out48.wav`.
- `piper` binary lives in `.venv-audio/bin` (on PATH after env.sh).

## Voices (screened 2026-07-27, same 31-word paragraph, faster-whisper base/int8 round-trip)

| voice | dataset license (voice card wording) | ASR word recovery | speed | spectrogram | verdict |
|---|---|---|---|---|---|
| `en_US-ljspeech-high` | "public domain" (LJSpeech, trained from scratch) | 31/31 = 100% | 12.65 s audio / 2.45 s = **5.2x RT** | full-band to 11 kHz, clean | **commercial DEFAULT** |
| `en_US-joe-medium` | "CC0" — but card says "Finetuned from U.S. English lessac voice" (Blizzard lineage) | 31/31 = 100% | 11.42 s / 1.07 s = 10.7x RT | full-band, clean | runner-up; lineage caveat |
| `en_US-lessac-medium` | Blizzard 2013 (murky for commercial) | 27/31 = 87.1% | 12.24 s / 1.11 s = 11.0x RT | cuts ~8 kHz | drafts / non-commercial only |

All three on disk in `$AUDIO/assets/models/piper/`. Other voices: huggingface
`rhasspy/piper-voices` (.onnx + .onnx.json pair; read the voice's MODEL_CARD).

## License / ledger
piper engine: MIT. **A piper voice's "license" field describes the training
DATASET, not the model file** — check lineage too (joe is CC0 data but finetuned
from lessac). Default ledger row:
```
2026-07-27	/abs/path/out.wav	piper-tts	en_US-ljspeech-high	MIT model; dataset: public domain (LJSpeech)	yes
```

## When to pick
- Anything that may ship commercially: `en_US-ljspeech-high` (the default).
- Bulk / long-form / draft narration, hour-long jobs: piper (speed wins);
  lessac/joe medium are ~2x faster than ljspeech-high if drafts need volume.
- Need noticeably more natural prosody: speak-kokoro.md.
- Draft-only cloud polish: speak-edge.md.

## Gotchas
- Plain text only; SSML tags are read aloud literally.
- Loudness varies with text (~-17 dB RMS observed); loudnorm as last step.
- narrate.py wraps all of this (chunking, cache, gaps, loudnorm).
