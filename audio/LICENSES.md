# LICENSES.md — Auditory Engine licensing ledger doctrine

Audio models are a licensing minefield: several of the best local generators are
**non-commercial only**. Nothing leaves this engine without a known license, and
every generated/downloaded asset gets a ledger row. "It sounds fine" is not a
license check.

## Per-lane license truth table

| Lane | Component | License | Commercial use | Notes |
|---|---|---|---|---|
| TTS (local) | Piper (code) | GPL-3.0 (code) | yes (output) | Voices are **individually licensed** — check each voice's MODEL_CARD before shipping. **Caveat: a voice card's "License" field describes the training DATASET, not the .onnx file — check finetune lineage too.** |
| TTS (local) | Piper voice `en_US-ljspeech-high` | dataset: "public domain" (LJSpeech), trained from scratch | yes — **commercial default** | Screened 2026-07-27: 100% ASR word recovery, clean full-band spectrogram, ~5x RT. |
| TTS (local) | Piper voice `en_US-joe-medium` | dataset: "CC0" | yes, with caveat | Card says "Finetuned from U.S. English lessac voice" → inherits Blizzard-2013 lineage. Runner-up only. |
| TTS (local) | Piper voice `en_US-lessac-medium` | Blizzard 2013 (murky) | **treat as NO** | Drafts / non-commercial only. |
| TTS (local) | Kokoro | Apache-2.0 | yes | Cleanest local TTS license. Default commercial lane. |
| TTS (local) | Chatterbox | MIT | yes | Output is **watermarked** (Perth watermark) — disclose if it matters downstream. |
| TTS (local) | XTTS-v2 (Coqui) | CPML | **NO** | Coqui Public Model License = non-commercial. Internal/demo only. |
| TTS (cloud-ish) | edge-tts | unofficial endpoint | **gray — NO** | Reverse-engineered Edge endpoint: no SLA, no ToS grant, can die any day. Internal drafts only, never deliverables. |
| Music/SFX gen | MusicGen / AudioGen weights | **CC-BY-NC 4.0** | **NO** | Meta's weights are NonCommercial. Code is MIT, weights are not. Commercial music → Stability/Replicate (paid) or licensed stock. |
| MIDI render | FluidR3_GM.sf2 | MIT | yes | Safe everywhere. |
| ASR | whisper ggml / faster-whisper models | MIT | yes | Transcripts unencumbered. |
| Denoise | RNNoise models (sh.rnnn etc.) | BSD-3-Clause | yes | |
| Cloud TTS/SFX | ElevenLabs **free plan** | ToS | **attribution + non-commercial** | Paid plans unlock commercial. Ledger rows from ElevenLabs-free must say `attribution`. |
| CC assets | Freesound downloads | per-asset (CC0/CC-BY/CC-BY-NC) | per-asset | Filter at search time; CC-BY needs author credit in the ledger row; skip NC for shippables. |

**Rules of thumb:**
- Commercial deliverable → Kokoro / Piper(free voice) / Chatterbox / FluidR3 / CC0 assets only.
- MusicGen, AudioGen, XTTS-v2, edge-tts, ElevenLabs-free output: **never in commercial work**.
- When a lane is added, add its row here BEFORE first generation.

## The ledger convention

Every generator/downloader appends one TSV row to `$AUDIO_LEDGER`
(`$HOME/sensory-engine/audio/assets/generated/LEDGER.tsv`).

Columns (tab-separated):

```
iso_date	file	tool	model/voice	license	commercial_ok
```

- `iso_date` — `date -u +%Y-%m-%dT%H:%M:%SZ`
- `file` — path relative to `$AUDIO_GEN` (or absolute if elsewhere)
- `tool` — generator binary/rail (`piper`, `kokoro`, `musicgen`, `elevenlabs`, `freesound`, ...)
- `model/voice` — exact model or voice id used
- `license` — SPDX id or short name (`Apache-2.0`, `CC-BY-NC-4.0`, `CC0-1.0`, `ToS-free-plan`, ...)
- `commercial_ok` — `yes` | `no` | `attribution` (attribution = usable commercially only with credit; put the credit text in the file's sidecar or the ledger file column)

Append pattern:

```sh
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  "voiceover-final.wav" "kokoro" "af_heart" "Apache-2.0" "yes" >> "$AUDIO_LEDGER"
```

Audit any time: `column -t -s$'\t' "$AUDIO_LEDGER"` — and grep for `no` before
anything ships: `awk -F'\t' '$6=="no"' "$AUDIO_LEDGER"`.
