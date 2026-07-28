---
name: audio-hear
description: Transcribe, diarize, analyze, and QC any audio — ASR with subtitles, who-spoke-when, BPM/key, sound classification, loudness forensics, spectrograms you can Read. Use for any "what does this audio contain/say" task.
---

# audio-hear — the engine's ears ($0, local)

Source `. "$HOME/sensory-engine/audio/bin/env.sh"` first. One-shot hearing:

```bash
"$HOME/sensory-engine/audio/bin/asr.sh" <any-audio-or-video> [outbase]
```
→ `.txt` + `.srt` + `.vtt` + `.json` (timestamps), auto 16kHz-mono normalization,
VAD anti-hallucination (0 segments on music/tones is CORRECT behavior, not a bug).

| Need | Verified lane |
|---|---|
| Best-practice ASR knobs | `audio/recipes/hear-asr.md` — base/int8, `vad_filter=True` always, lazy generator (`list()` it) |
| Subtitles from segments | `audio/bin/whisper_to_srt.py in.wav outbase [--words]` |
| Who spoke when | `hear-diarize.md` — pyannote `pyannote-community/speaker-diarization-community-1` (NO token, run `HF_HUB_OFFLINE=1`), 4.x API: `out.speaker_diarization.itertracks(yield_label=True)` |
| See the sound | `hear-see-sound.md` + `bin/see.sh` (audio → transcript + spectrogram + waveform + qc.txt). Readable from PNGs: silence gaps, speech-vs-music texture, hum lines, clipping. NOT readable: words, exact pitches |
| Loudness/clip QC | `hear-qc.md` — ebur128 (I/LRA/TP), astats (mono has NO "Overall" section) |
| BPM / key / notes | `hear-music.md` — essentia most accurate (RhythmExtractor2013 multifeature, KeyExtractor); librosa may return half-tempo (accept t or 2t); `aubionotes` for monophonic notes |
| What IS this sound | `hear-classify.md` — PANNs 527 classes via `$VENV_TORCH` (cached in ~/panns_data — never re-download; it shells to wget which macOS lacks) |
| What song is this | `hear-fingerprint.md` — `fpcalc -json` (needs ≥3-4s audio); AcoustID lookup is key-gated dormant |
| Zero-python fallback | `whisper-cli` + `$AUDIO/assets/models/ggml-base.en.bin` (~2s per 6s clip) |

Escalation: local faster-whisper → Groq free 8h/day (key-gated) → Deepgram/AssemblyAI
credits. Open questions about audio ("summarize this meeting") need Gemini (key-gated).
