# RAILS.md — Dormant Paid-Rail Layer

Every rail below is **dormant**: no key exists on this machine, nothing here has been
called, and nothing may be called until a key appears. Keys live in
`$HOME/sensory-engine/.env` (copy from `.env.template`, `chmod 600`). Load with:

```sh
set -a; . "$HOME/sensory-engine/.env"; set +a
```

Check rail status any time: `activate-rails.sh` (prints ACTIVE/dormant table, never
prints key values). One-shot generation once keys exist: `gen-image-rails.sh <gemini|openai|bfl> "prompt" out.png`.

**MODEL DISCOVERY IS MANDATORY on every rail.** Model IDs drift constantly — always
hit the provider's list-models endpoint (or fal `search_models`) at runtime and pick
from live results. Never hardcode a model ID in a recipe.

**MCP secret gotcha:** `claude mcp add ... --header "Authorization: Bearer $KEY"` expands
the variable at add-time and lands the secret **plaintext in `~/.claude.json`**. Prefer
the unexpanded `${VAR}` form (single-quote the header so the shell doesn't expand it);
Claude Code expands env vars at connect time.

**SKIP Higgsfield MCP** — browser-OAuth only, hangs forever in headless sessions.

---

## Gemini (Google)

- **Unlocks:** Nano Banana image generation + editing, Veo 3.1 video, and a generous
  **free VISION tier** (image + video understanding).
- **Key:** `GEMINI_API_KEY` — https://aistudio.google.com/apikey
- **Pricing reality (2026):** image **generation** is paid-only via the API. The
  "500 free images/day" claim is the AI Studio **web UI**, not the API. Vision
  (understanding) has a real free tier.
- **Activation (mcp-image MCP — Nano Banana / GPT Image gen+edit) — run ONLY when key exists:**
  ```sh
  claude mcp add mcp-image --env GEMINI_API_KEY=$GEMINI_API_KEY --env IMAGE_OUTPUT_DIR=$HOME/sensory-engine/assets/generated -- npx -y mcp-image
  ```
  `IMAGE_OUTPUT_DIR` must be **ABSOLUTE**. Knobs: `IMAGE_QUALITY=fast|balanced|quality`;
  `SKIP_PROMPT_ENHANCEMENT=true` (cost knob — skips an extra LLM call).
- **Direct API shape:** discover first — `GET https://generativelanguage.googleapis.com/v1beta/models`
  (header `x-goog-api-key: $GEMINI_API_KEY`), then
  `POST /v1beta/models/<discovered-id>:generateContent`. If the **Interactions API**
  (`POST /v1beta/interactions`) is available, prefer it as primary.
- **Veo video:** `POST models/<veo-id>:predictLongRunning` then poll the returned
  operation until done. Results are retained only **~2 days** — download immediately.
- **Free VISION lane (key-gated, $0):** upload media via Files API
  (`POST /upload/v1beta/files`), poll file state until `ACTIVE`, then reference the
  file URI in `generateContent`. Trim video clips first (ffmpeg) — shorter clips
  upload and process faster and cost fewer tokens.
- **Smoke test (verified-shape, run only with key):**
  ```sh
  curl -s -H "x-goog-api-key: $GEMINI_API_KEY" "https://generativelanguage.googleapis.com/v1beta/models" | head -c 400
  gen-image-rails.sh gemini "a red cube on white" /tmp/gemini-smoke.png
  ```
- **Cost guardrails:** ONE image, never four. All Google-generated media carries a
  **SynthID watermark** — flag it in any print/provenance workflow.

## OpenAI

- **Unlocks:** GPT Image generation + editing. **No free tier.**
- **Key:** `OPENAI_API_KEY` — https://platform.openai.com/api-keys
- **Direct API shape:** discover — `GET https://api.openai.com/v1/models`
  (Bearer auth), pick a live `gpt-image-*` id, then
  `POST /v1/images/generations` with `"quality":"low"` for smoke tests.
- **Smoke test (run only with key):**
  ```sh
  curl -s https://api.openai.com/v1/models -H "Authorization: Bearer $OPENAI_API_KEY" | head -c 400
  gen-image-rails.sh openai "a red cube on white" /tmp/openai-smoke.png
  ```
- **Cost guardrails:** `quality:"low"`, `n:1`, smallest size for smoke tests.

## fal.ai

- **Unlocks:** ~1000 models — FLUX.2, Kling 3 video, upscalers — via MCP.
- **Key:** `FAL_KEY` — https://fal.ai/dashboard/keys
- **Activation (run ONLY when key exists):**
  ```sh
  claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp --header "Authorization: Bearer $FAL_KEY"
  ```
  Tools: `search_models` / `get_model_schema` / `get_pricing` / `run_model` / `upload_file`.
  Use `search_models` for runtime model discovery **including upscalers** — search
  "ESRGAN" / "clarity upscaler". (Local Real-ESRGAN needs Vulkan/GPU — not available
  on this machine, so upscaling goes through this rail.)
- **Kling video via fal queue:** `POST https://queue.fal.run/fal-ai/kling-video/...`
  → poll the **returned** `status_url`. **Never hand-build queue URLs.**
- **Smoke test (run only with key):**
  ```sh
  curl -s -H "Authorization: Key $FAL_KEY" "https://fal.run/fal-ai/flux/schnell" -d '{"prompt":"red cube","num_images":1}' -H "Content-Type: application/json"
  ```
- **Cost guardrails:** check `get_pricing` before `run_model`; schnell-class for
  smoke; queue+poll (never sync) for video.

## Replicate

- **Unlocks:** open-model zoo (image/video/audio/upscale).
- **Key:** `REPLICATE_API_TOKEN` — https://replicate.com/account/api-tokens
- **Activation (headless-safe local stdio — NOT the OAuth remote; run ONLY when key exists):**
  ```sh
  claude mcp add replicate --env REPLICATE_API_TOKEN=$REPLICATE_API_TOKEN -- npx -y replicate-mcp
  ```
- **Direct API shape:** discover — `GET https://api.replicate.com/v1/models`
  (`Authorization: Bearer $REPLICATE_API_TOKEN`); run via
  `POST /v1/models/<owner>/<name>/predictions` with `Prefer: wait` only for fast
  models; otherwise poll the prediction URL.
- **Smoke test (run only with key):**
  ```sh
  curl -s -H "Authorization: Bearer $REPLICATE_API_TOKEN" https://api.replicate.com/v1/account
  ```
- **Cost guardrails:** cheapest schnell-class model for smoke; one output.

## Black Forest Labs (BFL)

- **Unlocks:** FLUX.2 direct (highest-quality FLUX without middlemen).
- **Key:** `BFL_API_KEY` — https://dashboard.bfl.ai
- **Direct API shape (async, always):** `POST https://api.bfl.ai/v1/flux-2-*`
  (header `x-key: $BFL_API_KEY`) returns `id` + `polling_url` → poll `polling_url`
  until `status: Ready` → result contains a **signed URL that expires in ~10 minutes —
  download IMMEDIATELY.** Endpoint names drift (`flux-2-pro`, `flux-2-flex`, ...):
  probe candidates at runtime, don't hardcode (see `gen-image-rails.sh bfl`).
- **Smoke test (run only with key):**
  ```sh
  gen-image-rails.sh bfl "a red cube on white" /tmp/bfl-smoke.png
  ```
- **Cost guardrails:** one image; lowest-step/flex settings for smoke.

## RunwayML

- **Unlocks:** Gen-4.5 video generation. **$10 minimum** credit purchase.
- **Key:** `RUNWAYML_API_SECRET` — https://dev.runwayml.com
- **Direct API shape:** every request needs the **literal header**
  `X-Runway-Version: 2024-11-06` plus `Authorization: Bearer $RUNWAYML_API_SECRET`.
  `POST https://api.dev.runwayml.com/v1/image_to_video` → poll `GET /v1/tasks/<id>`.
- **Smoke test (run only with key):**
  ```sh
  curl -s https://api.dev.runwayml.com/v1/organization -H "Authorization: Bearer $RUNWAYML_API_SECRET" -H "X-Runway-Version: 2024-11-06"
  ```
- **Cost guardrails:** video is the most expensive rail — shortest duration, queue+poll,
  never generate speculatively.

## Hugging Face

- **Unlocks:** free MCP tools + ZeroGPU Spaces inference.
- **Key:** `HF_TOKEN` — https://huggingface.co/settings/tokens
- **Activation (run ONLY when key exists):**
  ```sh
  claude mcp add hf-mcp-server -t http https://huggingface.co/mcp -H "Authorization: Bearer $HF_TOKEN"
  ```
- **Smoke test (run only with key):**
  ```sh
  curl -s -H "Authorization: Bearer $HF_TOKEN" https://huggingface.co/api/whoami-v2
  ```
- **Cost guardrails:** free tier; ZeroGPU Spaces have queue waits — not for tight loops.

## Groq — free VISION lane

- **Unlocks:** free, fast Llama-4 multimodal (image understanding).
- **Key:** `GROQ_API_KEY` — https://console.groq.com/keys
- **Direct API shape (OpenAI-compatible):** discover — `GET https://api.groq.com/openai/v1/models`,
  pick a live `llama-4-*` vision model, then `POST /openai/v1/chat/completions`
  with an `image_url` (data: URI works) content part.
- **Smoke test (run only with key):**
  ```sh
  curl -s https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY" | head -c 400
  ```
- **Cost guardrails:** free but rate-limited; batch small.

## Cloudflare Workers AI

- **Unlocks:** free FLUX-schnell image gen — 10k neurons/day.
- **Keys:** `CLOUDFLARE_API_TOKEN` + `CLOUDFLARE_ACCOUNT_ID` — https://dash.cloudflare.com
- **Direct API shape:** discover — `GET https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/models/search`,
  then `POST .../ai/run/<discovered-flux-schnell-id>` with `{"prompt":"..."}`
  (Bearer token auth). Response is base64 or binary PNG depending on model.
- **Smoke test (run only with both values):**
  ```sh
  curl -s -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/models/search?search=flux" | head -c 400
  ```
- **Cost guardrails:** free 10k neurons/day; schnell only.

## Together AI

- **Unlocks:** open models incl. FLUX-schnell image gen.
- **Key:** `TOGETHER_API_KEY` — https://api.together.ai (settings → API keys)
- **Direct API shape (OpenAI-compatible):** discover — `GET https://api.together.xyz/v1/models`,
  then `POST /v1/images/generations` with a discovered FLUX-schnell id, `n:1`, low steps.
- **Smoke test (run only with key):**
  ```sh
  curl -s https://api.together.xyz/v1/models -H "Authorization: Bearer $TOGETHER_API_KEY" | head -c 400
  ```
- **Cost guardrails:** schnell-class, steps<=4, one image.

---

## Global cost guardrails

1. **One image, not four.** Default `n=1` everywhere; never accept a provider default of 4.
2. **Smoke tests use the cheapest knob:** `quality:"low"` (OpenAI), schnell-class
   models (fal/CF/Together), `IMAGE_QUALITY=fast` + `SKIP_PROMPT_ENHANCEMENT=true` (mcp-image).
3. **Video is always queue+poll, never sync** — sync holds a connection and retries bill twice.
4. **Download immediately:** BFL signed URLs die in ~10 min; Veo results in ~2 days.
5. **Provenance:** Google-generated media (Nano Banana, Veo) carries a **SynthID
   watermark** — must be flagged in print/provenance pipelines.
6. **Discovery before generation, every time** — a 404 on a stale model ID can still
   bill on some providers' retry wrappers.

## Free key-gated VISION lanes (understanding, not generation)

- **Gemini free tier:** vision + video understanding. Files API upload → poll until
  `ACTIVE` → `generateContent` referencing the file. Trim clips with ffmpeg first.
  (Generation is paid; understanding is free-tier.)
- **Groq free:** Llama-4 multimodal chat completions with image parts. Fast, free,
  rate-limited.

## Seedance (ByteDance) — the arena leader, two lanes (added 2026-07-27)

Seedance 2.0 tops the July 2026 blind-vote video arena. Access:
- **fal lane (live NOW):** `FAL_KEY` — Seedance 2.0 live on fal since 2026-04-09
  (Replicate since 2026-04-20). Discover exact endpoints via fal MCP
  `search_models("seedance")` — never hardcode; queue+poll like all video.
- **Direct lane (first-day access to NEW versions):** `BYTEPLUS_API_KEY` via
  BytePlus ModelArk (international; ark.cn-beijing is the China platform).
  Seedance 2.0 = `doubao-seedance-2-0-*` (+ `-fast` variant); **Seedance 2.5**
  opened here ~2026-07-16 (30s clips, up to ~50 multimodal reference inputs
  claimed). New Seedance versions ship to BytePlus BEFORE aggregators —
  this is the "I want it on day one" rail.
- **Caveats (2026-07):** commercial-use terms for 2.5 not yet confirmed to match
  2.0; press flags unresolved copyright-risk questions; NO indemnification
  (unlike Veo/Lyria). Treat early integrations as exploratory; ledger every
  output. Check current status: `bin/check-seedance.sh`.

## Seedance pricing — DECODED (2026-07-28, validated against a real $47 bill)

**Formula:** cost/s = W×H×24fps/1024/1000 × unit_price. fal's "unit" = 1,000
Seedance video tokens. Audio is FREE (schema-verified) — never a cost lever.
Reference IMAGES free; reference VIDEO input seconds bill at **0.6× the output
resolution rate** (budget the blockout/motion-ref surcharge!).

| Host / tier | 480p | 720p | 1080p |
|---|---|---|---|
| fal standard | $0.135 | **$0.303** (doc-verified) | **$0.682** (anchor-confirmed) |
| fal fast (0.8×) | $0.108 | $0.242 (verified) | $0.546 |
| fal mini (0.5×) | **$0.072** | $0.155 | — |
| **BytePlus PAYG (first-party)** | — | **$0.152** | **$0.374** |
| BytePlus + resource pack ($30.10/7M tok, 90-day expiry) | — | $0.093 | **$0.21** |
| BytePlus fast / mini (720p) | — | $0.12 / $0.076 | — |
| Replicate | ≈ fal | ≈ fal | ≈ fal (skip) |

4K ≈ $2.73/s DERIVED — confirm with a short probe before ever using.
BytePlus trial: 500k free tokens (≈10s of 1080p). The $47 fal job would have
been ~$26 BytePlus PAYG / ~$15 on a pack. **Verdict: fal = convenience tier;
BytePlus = production tier; mini 480p = iteration tier ($0.72/10s draft).**
