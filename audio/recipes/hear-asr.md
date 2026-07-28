# hear-asr — speech-to-text (faster-whisper CPU + whisper-cli fallback)

Purpose: canonical transcription lane. faster-whisper in $VENV_AUDIO is the default;
whisper-cli (whisper.cpp) is the zero-python fallback.

## Canon
- ASR input canon: 16 kHz mono (`ffmpeg -i in -ar 16000 -ac 1 out.wav`). faster-whisper
  resamples internally so any input works, but pre-convert for whisper-cli (it REQUIRES 16k wav).
- ALWAYS `vad_filter=True` — prevents hallucinated text in silence/noise regions.
- The result of `transcribe()` is a LAZY GENERATOR. Nothing runs until you iterate.
  `list(segments)` it before timing/counting or the "transcription" takes 0.0s and is empty
  after one pass.

## Verified recipe (base, int8, CPU)
```python
from faster_whisper import WhisperModel
model = WhisperModel("base", device="cpu", compute_type="int8")
segments, info = model.transcribe(path, vad_filter=True)
segments = list(segments)          # LAZY GENERATOR — materialize!
# info.language, info.language_probability, info.duration
# seg.start, seg.end, seg.text
```

Verified on $AUDIO_TEST/fixture-2speakers.wav (11.29 s, two speakers):
- language=en p=1.00; 4 segments, timestamps 0.00-3.92 / 3.92-5.68 / 5.68-10.44 / 10.44-11.24
  (matches known speaker layout: Samantha 0-4.9s, Daniel 5.5-11.3s).
- Transcript correct: "The morning fog rolled slowly across the harbor ... tide to turn." /
  "Deep beneath the old library the archivists catalogued forgotten manuscripts by candlelight every winter."

## Benchmarks (this Mac, 16 cores, measured 2026-07)
| model | wall on 11.3 s clip | notes |
|---|---|---|
| base int8 + VAD | 0.90 s | default lane |
| base int8 + VAD + word_timestamps | 0.87 s | see below |
| tiny int8 + VAD | 0.45 s | 2x faster; "harbour" spelling drift, otherwise identical |
| whisper-cli ggml-base.en | 0.51 s real | zero-python; Metal-accelerated |

- word_timestamps: MEASURED overhead on this 11 s clip was within noise (0.87 vs 0.90 s —
  effectively free at this length). The oft-quoted ~30% penalty only materializes on long
  files; still, only request words when you need them (SRT splitting, karaoke, diarize-merge).
  Word objects: `seg.words -> [.word, .start, .end]`; starts/ends are np.float64 — cast with float().
- `task='translate'` — same call, add `task="translate"` to transcribe() for any-language -> English.

## whisper-cli fallback (no python at all)
```bash
ffmpeg -y -i in.audio -ar 16000 -ac 1 /tmp/asr16k.wav
whisper-cli -m $AUDIO/assets/models/ggml-base.en.bin -f /tmp/asr16k.wav -np
```
Verified: 0.51 s real on the 11.3 s fixture (historically ~2 s on a 6 s clip cold; model load
dominates). `-oj`/`-osrt` flags give JSON/SRT output. English-only model (base.en).

## Routing
- Jobs > 20 min of audio: prefer the Groq free lane (whisper-large-v3-turbo) WHEN a
  GROQ_API_KEY is present — order-of-magnitude faster than local CPU. Key-gated, dormant;
  local base remains the keyless default at roughly 12x realtime.

## Gotchas
- HF Hub warning "unauthenticated requests" on first model download is benign; models cache
  under ~/.cache/huggingface.
- tiny drifts on spelling/rare words; base is the accuracy floor for anything kept.
- SRT/VTT emission: use audio/bin/whisper_to_srt.py (see hear- recipes).
