# SOTA MODE — account setup walkthrough (researched 2026-07-27)

> **STATUS 2026-07-28: ACTIVE.** Completed: Gemini (paid billing ✓), fal
> (budget-capped ✓), ElevenLabs (Starter tier, not Creator — 40k chars/mo,
> commercial ✓), all 7 free keys ✓, Groq Orpheus terms accepted ✓. MCPs wired.
> Gauntlet T08/T09/T11 green with live rails. Remaining if wanted: BytePlus
> (Seedance day-one), OpenAI (GPT Image 2), Runway (v2v), Cartesia (realtime
> TTS), ElevenLabs Creator upgrade when 40k chars/mo pinches.

## How handoff works (read once)

Keys never go into chat. Put them in **`~/sensory-engine/.env`**:

```bash
cp ~/sensory-engine/.env.template ~/sensory-engine/.env   # if not done yet
chmod 600 ~/sensory-engine/.env
# then fill in ONLY the keys you have, e.g.  GEMINI_API_KEY=xxxx
```

Then tell Claude "keys are in" — activation from there is automated:
`rails.sh status` detects them, each rail gets its documented cheapest-settings
smoke test, MCPs get wired (fal, ElevenLabs, mcp-image, HF), and the
key-gated gauntlet sections light up. Cost guardrails are already in the
scripts (one image not four, queue+poll video, runtime model discovery).

## Tier 1 — the core (do these; ~$25/mo fixed + usage)

| # | Account | Where | Setup notes | What it unlocks | Est. cost | Hand over |
|---|---|---|---|---|---|---|
| 1 | **Google AI Studio** | aistudio.google.com/apikey | Google sign-in → create key → **enable paid billing** (Cloud billing link in AI Studio) — image gen/Veo/Lyria are paid-only; vision/audio understanding + flash TTS stay free | Nano Banana Pro (#1 image EDITING), Veo 3.1 video w/ native audio, Lyria 3 full songs ($0.08/track), free understanding tiers | usage: ~$10–40/mo (images $0.045–0.134; Veo Fast ≈$1.20/10s clip, Standard ≈$4/10s) | `GEMINI_API_KEY` |
| 2 | **fal.ai** | fal.ai/dashboard/keys | GitHub/Google sign-up → add card (pay-as-you-go) → **set a monthly budget cap in the dashboard** (suggest $50) | Kling 3.0 (#1 purchasable video), **Seedance 2.0**, FLUX.2 ($0.03/img), Seedream 4.5 editing, all upscalers, MiniMax full songs ($0.03), cheap draft video (Wan/Hailuo ~$0.05/s) | usage: ~$10–40/mo (Kling ≈$1.10/10s) | `FAL_KEY` |
| 3 | **ElevenLabs** | elevenlabs.io → pricing → **Creator** | $22/mo, first month $11. Creator tier is the point: commercial license + none of the free-tier datacenter-IP auto-disable risk | Eleven v3 voice (the realism/cloning benchmark), instant voice cloning, SFX | **$22/mo fixed** (~220k chars ≈ 4–5 hrs of speech) | `ELEVENLABS_API_KEY` |
| 4 | **BytePlus ModelArk** | console.byteplus.com | International ByteDance cloud console — sign-up may ask for card + more verification friction than the others | **Seedance day-one access** (2.5 live there since ~Jul 16; new versions land here BEFORE fal). Caveat: no copyright indemnification, 2.5 commercial terms still settling | pay-per-use, pricing at signup (expect Kling-ballpark per second) | `BYTEPLUS_API_KEY` |

## Tier 2 — situational (add when the need appears)

| Account | Where | When to buy | Est. cost | Hand over |
|---|---|---|---|---|
| OpenAI Platform | platform.openai.com/api-keys | You want absolute #1 raw image generation (GPT Image 2, ~$0.04/img). **NOT for video — Sora API sunsets 2026-09-24** | prepaid credits, $5 min | `OPENAI_API_KEY` |
| Runway | dev.runwayml.com | You want to EDIT real footage (Gen-4.5 + Aleph 2.0 v2v: restyle/remove/relight — direct-only, no aggregator has it) | $10 min credit; $0.12–0.28/s | `RUNWAYML_API_SECRET` |
| Cartesia | cartesia.ai | You want realtime/conversational voice (~40ms latency leader) | **$5/mo** Pro incl. commercial license | `CARTESIA_API_KEY` |

## Tier 3 — free keys (grab all, ~15 minutes, no cards)

| Account | Where | What it unlocks | Hand over |
|---|---|---|---|
| Groq | console.groq.com/keys | 8h/day FREE pro-grade Whisper ASR + Llama-4 vision | `GROQ_API_KEY` |
| Cloudflare | dash.cloudflare.com/profile/api-tokens | 10k neurons/day free FLUX-schnell (needs a token with Workers-AI permission **and** your account ID — two values) | `CLOUDFLARE_API_TOKEN` + `CLOUDFLARE_ACCOUNT_ID` |
| Hugging Face | huggingface.co/settings/tokens | Free MCP hub search + ZeroGPU spaces (read token is fine) | `HF_TOKEN` |
| Deepgram | deepgram.com signup | $200 credit ≈ 430 h ASR, no card | `DEEPGRAM_API_KEY` |
| AssemblyAI | assemblyai.com signup | 185 h ASR + chapters/sentiment, no card | `ASSEMBLYAI_API_KEY` |
| AcoustID | acoustid.org/new-application | what-song-is-this lookups | `ACOUSTID_API_KEY` |
| Freesound | freesound.org/apiv2/apply | CC sound-effect search/download | `FREESOUND_API_KEY` |

## The bill, honestly
- **Fixed:** $22/mo (ElevenLabs Creator; $11 first month). +$5 Cartesia if taken.
- **Usage (Gemini + fal + BytePlus):** ~$30–80/mo experimenting hard — video
  seconds dominate everything; images and songs are pennies.
- **Realistic total: $50–100/mo** at full SOTA throttle; first month closer to $40.

## What happens the moment keys land (Claude's job, not yours)
1. `bin/activate-rails.sh` + `audio/bin/rails.sh status` — detect, never echo values.
2. Per-rail smoke test at cheapest settings (one low-quality image, 5-word TTS,
   `GET /v1/user` for ElevenLabs FIRST, list-models before any generation).
3. Wire MCPs: fal, ElevenLabs (with BASE_PATH), mcp-image (Gemini), HF.
4. Update CAPABILITIES.md rails table (LIVE/dormant) + re-run key-gated gauntlet
   sections (T08 rails, T09 quality rails, audio T11).
