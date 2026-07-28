---
name: audio-speak
description: Text-to-speech, long-form narration, voice cloning, music and SFX generation at $0 — Piper/Kokoro/edge-tts, Chatterbox cloning, MIDI composition, MusicGen. Use for any "narrate / speak / make music or sound effects" task.
---

# audio-speak — voice & music generation

Source `. "$HOME/sensory-engine/audio/bin/env.sh"`. Every generated asset gets a
LEDGER row (`$AUDIO_LEDGER`: date, file, tool, model, license, commercial_ok).

**Long-form narration (the workhorse):**
```bash
"$HOME/sensory-engine/audio/bin/narrate.py" text.txt out.wav --engine piper --target-lufs -16
```
Normalizes text (digits→words, abbreviations, URLs), chunks, caches per-chunk
(RESUMES on failure — safe for hour-long jobs), concats with gaps, masters last.

| Lane | Speed (measured) | License | When |
|---|---|---|---|
| Piper (`speak-piper.md`) | ~5x realtime | GPL code, per-voice licenses; default voice `en_US-ljspeech-high` (public-domain LJSpeech data, commercial-clean); lessac = drafts/non-commercial only | default narrator |
| Kokoro (`speak-kokoro.md`) | ~4.5x realtime | Apache-2.0 (commercial OK) | quality + clean license |
| edge-tts (`speak-edge.md`) | ~5x RT, network | unofficial endpoint, no SLA | drafts only |
| Chatterbox cloning (`speak-clone.md`) | 0.2x cold → ~1x warm | MIT, Perth-watermarked output | zero-shot cloning from ~10s reference; batch all chunks in ONE process; `norm_loudness=False` on MPS |
| Gemini/ElevenLabs/OpenAI TTS | key-gated | see `audio/RAILS.md` | style control / premium |

**Music at $0:** `bin/make-music.py out.mid --bpm 100 --bars 8 --style chill` →
fluidsynth → loudnorm master (`music-midi.md`) — fully commercial-safe (own
composition + MIT soundfont). Trim fluidsynth's reverb-tail padding (`-t bars*4*60/bpm`).
MusicGen-small local: ~4x slower than realtime, **CC-BY-NC — never commercial**
(`music-musicgen.md`, run in `$VENV_TORCH`, transformers ≥5.14 — the chatterbox
venv's 5.2.0 breaks it). SFX cookbook: `music-sfx.md` (sox synth, commercial-safe).
Audio→MIDI: `bin/audio2midi.py` (librosa pyin, monophonic; basic-pitch has no
py3.14 path). Suno: NO public API — do not wire, all "suno-api" packages are ToS scrapers.
