# AUDIO RAILS.md — Dormant Key-Gated Audio Rails (Sensory Engine part 2)

Every rail below is **dormant**: no key exists on this machine, nothing has been
called, and nothing may be called until a key appears. Keys live in
`$HOME/sensory-engine/.env` (copy from `.env.template`, `chmod 600`). Load with:

```sh
set -a; . "$HOME/sensory-engine/.env"; set +a
```

Check status: `rails.sh status` (LIVE/DORMANT table, never prints values).
Get activation instructions: `rails.sh activate <rail>`.

**Model discovery is mandatory** — model IDs drift constantly. Always hit the
provider's list-models endpoint at runtime; never hardcode a model ID in a recipe.

Every generation through a rail MUST append a row to `$AUDIO_LEDGER`
(see `LICENSES.md` for the TSV convention) and MUST be verified with
`$HOME/sensory-engine/audio/bin/verify_audio.sh` — no playback verification, ever.

---

## Groq (ASR + TTS)

- **Unlocks:** `whisper-large-v3-turbo` transcription at absurd speed, plus TTS
  (Orpheus). The workhorse free ASR rail once a key exists.
- **Key:** `GROQ_API_KEY` — https://console.groq.com/keys (free, no card).
- **Free-tier reality (verified July 2026):** whisper-large-v3-turbo free tier is
  **~8 h of audio/day (28,800 audio-seconds)**. Upload cap **~25 MB per request** —
  chunk long audio first:
  ```sh
  ffmpeg -i in.wav -ar 16000 -ac 1 -f segment -segment_time 600 -c:a flac chunk_%03d.flac
  ```
  (16 kHz mono FLAC ≈ smallest lossless payload per minute.)
  TTS: `canopylabs/orpheus-v1-english` — **10 RPM / 100 RPD** free.
  The old `playai-tts` model IDs are **dead** — do not use them.
- **Activation:** put key in `.env`, then **discover model IDs at runtime**:
  ```sh
  curl -s https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY" | jq -r '.data[].id'
  ```
- **Minimal smoke test (ASR, ~6 s of audio):**
  ```sh
  curl -s https://api.groq.com/openai/v1/audio/transcriptions \
    -H "Authorization: Bearer $GROQ_API_KEY" \
    -F model=whisper-large-v3-turbo \
    -F file=@"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .text
  # expect: "The kingfisher dives at dawn..."
  ```
- **Cost guardrails:** free tier; hard daily audio-second cap — batch big
  transcription jobs, don't loop retries blindly (429 = you're done for the day).
  TTS 100 RPD means: draft locally (piper/kokoro), spend Groq TTS on finals.

## Gemini (audio understanding + TTS)

- **Unlocks:** long-form audio *understanding* (summarize/QA/diarize-ish over up
  to **~9.5 h of audio in one prompt**), plus free TTS on the flash-tts models.
- **Key:** `GEMINI_API_KEY` — https://aistudio.google.com/apikey (also serves the
  image engine; one key, both engines).
- **Free-tier reality:** audio understanding has a real free tier. Audio is
  tokenized at **32 tokens per audio-second** (~115k tokens/hour — budget context
  accordingly). Files **>20 MB MUST go through the Files API** upload, not inline
  base64. TTS on `*flash*tts*` models is free-tier.
- **Activation:** discover current models at runtime:
  ```sh
  curl -s "https://generativelanguage.googleapis.com/v1beta/models?key=$GEMINI_API_KEY" | jq -r '.models[].name' | grep -Ei 'flash|tts'
  ```
- **Minimal smoke test (TTS):** response is **base64 PCM inside JSON** — decode
  then wrap:
  ```sh
  curl -s "https://generativelanguage.googleapis.com/v1beta/models/<flash-tts-model>:generateContent?key=$GEMINI_API_KEY" \
    -H 'Content-Type: application/json' \
    -d '{"contents":[{"parts":[{"text":"Say: the kingfisher returns at dusk."}]}],"generationConfig":{"responseModalities":["AUDIO"]}}' \
    | jq -r '.candidates[0].content.parts[0].inlineData.data' | base64 -d > /tmp/g.pcm
  ffmpeg -y -f s16le -ar 24000 -ac 1 -i /tmp/g.pcm out.wav
  ```
  Then `verify_audio.sh out.wav` + faster-whisper transcript check.
- **Cost guardrails:** stay on flash-family free tier; 32 tok/audio-sec means a
  2 h podcast ≈ 230k tokens — check model context window before sending.

## ElevenLabs (premium TTS + SFX)

- **Unlocks:** best-in-class TTS voices + short sound effects
  (`eleven_text_to_sound_v2`). MCP server available.
- **Key:** `ELEVENLABS_API_KEY` — https://elevenlabs.io (profile → API keys).
- **Free-tier reality:** **10,000 credits/month**, API access confirmed on the
  free plan, output is **non-commercial + attribution required** on free.
  **WARNING:** free-tier API access can be **auto-disabled from datacenter IPs**
  ("detected_unusual_activity"). Smoke-test `GET /v1/user` FIRST and surface any
  error verbatim before assuming the rail works.
- **Activation smoke test (run FIRST, costs 0 credits):**
  ```sh
  curl -s https://api.elevenlabs.io/v1/user -H "xi-api-key: $ELEVENLABS_API_KEY" | jq .
  ```
- **MCP (always set BASE_PATH — default output dir is ~/Desktop):**
  ```sh
  claude mcp add elevenlabs -e ELEVENLABS_API_KEY=$ELEVENLABS_API_KEY \
    -e ELEVENLABS_MCP_BASE_PATH=$HOME/sensory-engine/audio/assets/generated -- uvx elevenlabs-mcp
  ```
- **Cost guardrails:** 10k credits ≈ 10k characters of TTS. Reserve credits for
  final TTS takes + short SFX. **`/v1/music` is PAID-ONLY** — a single track can
  torch a month of credits; music routes to the local ladder instead.

## OpenAI (TTS + ASR, paid only)

- **Unlocks:** `gpt-4o-mini-tts` (steerable, instructed TTS) and
  `/v1/audio/transcriptions` (whisper/gpt-4o-transcribe family).
- **Key:** `OPENAI_API_KEY` — https://platform.openai.com/api-keys (also serves
  the image engine). **No free tier.**
- **Activation / smoke tests (pre-wired, run only with key + billing):**
  ```sh
  # TTS
  curl -s https://api.openai.com/v1/audio/speech -H "Authorization: Bearer $OPENAI_API_KEY" \
    -H 'Content-Type: application/json' \
    -d '{"model":"gpt-4o-mini-tts","voice":"alloy","input":"The kingfisher dives at dawn."}' -o out.mp3
  # ASR
  curl -s https://api.openai.com/v1/audio/transcriptions -H "Authorization: Bearer $OPENAI_API_KEY" \
    -F model=whisper-1 -F file=@"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .text
  ```
- **Cost guardrails:** paid per character / per audio-minute. Use Groq (free)
  for bulk ASR; use OpenAI TTS only when steerability matters.

## Deepgram (ASR)

- **Unlocks:** fast, accurate prerecorded + streaming ASR (nova family),
  diarization, smart formatting.
- **Key:** `DEEPGRAM_API_KEY` — https://console.deepgram.com (signup).
- **Free-tier reality:** **$200 signup credit, no card required ≈ ~430 h** of
  nova transcription. Genuinely large runway.
- **Smoke test:**
  ```sh
  curl -s "https://api.deepgram.com/v1/listen?model=nova-3&smart_format=true" \
    -H "Authorization: Token $DEEPGRAM_API_KEY" -H 'Content-Type: audio/wav' \
    --data-binary @"$HOME/sensory-engine/assets/test/fixture-speech.wav" \
    | jq -r '.results.channels[0].alternatives[0].transcript'
  ```
- **Cost guardrails:** credit is finite and non-renewing — check balance in the
  console; route routine ASR to Groq/local whisper, spend Deepgram on
  diarization/streaming jobs it's uniquely good at.

## AssemblyAI (ASR + audio intelligence)

- **Unlocks:** prerecorded ASR + speaker labels, chapters, sentiment,
  summarization; streaming ASR.
- **Key:** `ASSEMBLYAI_API_KEY` — https://www.assemblyai.com (dashboard).
- **Free-tier reality:** **185 h prerecorded + 333 h streaming free, no card.**
- **Smoke test (async: upload → submit → poll):**
  ```sh
  UP=$(curl -s https://api.assemblyai.com/v2/upload -H "authorization: $ASSEMBLYAI_API_KEY" \
       --data-binary @"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .upload_url)
  ID=$(curl -s https://api.assemblyai.com/v2/transcript -H "authorization: $ASSEMBLYAI_API_KEY" \
       -H 'content-type: application/json' -d "{\"audio_url\":\"$UP\"}" | jq -r .id)
  # poll: curl -s https://api.assemblyai.com/v2/transcript/$ID -H "authorization: $ASSEMBLYAI_API_KEY" | jq -r .status,.text
  ```
- **Cost guardrails:** free hours are generous but metered — one-shot the
  intelligence add-ons (chapters etc.) instead of re-submitting the same file.

## Stability (Stable Audio generation)

- **Unlocks:** text-to-audio music/ambience up to **3 minutes** per generation
  (Stable Audio 2.x API).
- **Key:** `STABILITY_API_KEY` — https://platform.stability.ai (account keys).
- **Free-tier reality:** trial credits only — realistically **~1–3 generations**
  before payment is required. Treat as a taster, not a pipeline.
- **Smoke test:**
  ```sh
  curl -s https://api.stability.ai/v2beta/audio/stable-audio-2/text-to-audio \
    -H "Authorization: Bearer $STABILITY_API_KEY" -H 'Accept: audio/*' \
    -F prompt='soft rain on a tin roof, distant thunder' -F duration=20 -F output_format=mp3 -o out.mp3
  ```
- **Cost guardrails:** each generation burns trial credits; generate at short
  durations first; music defaults to the local ladder (MusicGen) — Stability is
  for when quality demands it and someone is paying.

## Replicate (hosted audio model zoo)

- **Unlocks:** hosted MusicGen, Stable Audio, and hundreds of other audio models
  without local VRAM/thermal cost.
- **Key:** `REPLICATE_API_TOKEN` — https://replicate.com/account/api-tokens
  (also serves the image engine). **Card required.**
- **Free-tier reality:** none meaningful — pay-per-run, MusicGen/Stable Audio
  ≈ **$0.11/run** typical.
- **Smoke test:**
  ```sh
  curl -s https://api.replicate.com/v1/models/meta/musicgen \
    -H "Authorization: Bearer $REPLICATE_API_TOKEN" | jq -r .name,.latest_version.id
  ```
  (Metadata GET is free; actual runs cost money — submit a prediction only when
  a run is genuinely wanted.)
- **Cost guardrails:** every run bills; discover version IDs at runtime;
  set `Prefer: wait` or poll rather than resubmitting on timeout.

## AcoustID (fingerprint → track ID, genuinely free)

- **Unlocks:** audio fingerprinting identification: `fpcalc` fingerprint →
  AcoustID lookup → MusicBrainz recording ID → full metadata.
- **Key:** `ACOUSTID_API_KEY` — https://acoustid.org/new-application (free,
  instant, no card ever).
- **Free-tier reality:** genuinely free for non-commercial use; rate-limit ~3
  req/s. Needs `fpcalc` (chromaprint) locally.
- **Smoke test:**
  ```sh
  eval $(fpcalc -json song.mp3 | jq -r '"DUR=\(.duration|floor) FP=\(.fingerprint)"')
  curl -s "https://api.acoustid.org/v2/lookup?client=$ACOUSTID_API_KEY&meta=recordings+releasegroups&duration=$DUR&fingerprint=$FP" | jq .
  ```
- **Cost guardrails:** none needed — just respect the 3 req/s limit.

## Freesound (CC asset search, genuinely free)

- **Unlocks:** search + download of the largest CC sound-effect library.
- **Key:** `FREESOUND_API_KEY` — https://freesound.org/apiv2/apply (free,
  token auth for search + previews; OAuth2 only for original-quality downloads).
- **Free-tier reality:** free; default rate limit ~60 req/min, 2000/day.
- **Smoke test + license filter (ALWAYS filter license):**
  ```sh
  curl -s "https://freesound.org/apiv2/search/text/?query=door+creak&filter=license:%22Creative%20Commons%200%22&fields=id,name,license,previews&token=$FREESOUND_API_KEY" | jq '.results[:3]'
  ```
  Use `license:"Creative Commons 0"` for no-strings assets, or `license:"Attribution"`
  (CC-BY, credit the author in the ledger). **Avoid NonCommercial-licensed hits
  for anything shippable.**
- **Cost guardrails:** free; log every downloaded asset's license + author into
  `$AUDIO_LEDGER`.

## Suno — DO NOT WIRE

- **Status (July 2026):** Suno has **no public API** — access is an invite-only
  partner program. Every pip/npm package named "suno-api" is an unofficial
  **ToS-violating scraper** of the web app (cookie hijacking); wiring one risks
  account bans and silent breakage. **Do not install any of them.**
- **Watch this space:** if Suno ships a real public API, add a rail then.
- **Until then:** music generation routes to the local ladder (MusicGen via
  `$VENV_TORCH`, CC-BY-NC weights — see LICENSES.md) or Stability/Replicate
  when someone is paying.
