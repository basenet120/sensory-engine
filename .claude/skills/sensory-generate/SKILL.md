---
name: sensory-generate
description: Generate images (and video via paid rails) — free Pollinations lane always works with zero keys; key-gated rails for Cloudflare FLUX, Gemini, fal, OpenAI, BFL, Runway. Use for any "create/generate an image" task.
---

# sensory-generate — free first, rails dormant

Always-works $0 baseline (no key, no config):

```bash
"$HOME/sensory-engine/bin/gen-image.sh" "a red cube on a white table" out.png 1024x1024
```

It auto-escalates: Cloudflare FLUX-schnell when `CLOUDFLARE_API_TOKEN`+`ACCOUNT_ID`
exist (10k neurons/day free ≈ hundreds of images), else Pollinations (rate-limited,
best-effort; identical prompts are edge-cached ~forever — vary the prompt to get a
new image). Always `magick identify` the output — a failed generation can be an
HTML error page.

Paid rails: probe with `bin/activate-rails.sh` (never assume). Per-rail activation
commands, MCP wiring, smoke tests: `~/sensory-engine/RAILS.md`. Direct-API shapes:
`bin/gen-image-rails.sh <rail> <prompt> <out>`.

Cost guardrails when keys ARE present: ONE image not four; `quality: low` /
schnell-class for smoke tests; queue+poll (never sync) for video; **discover model
IDs at runtime via the provider's list-models endpoint — never hardcode** (IDs in
docs drift). Google-generated media carries SynthID watermarks — flag in
print/provenance contexts. Gemini free tier = vision only; its image GENERATION is
paid-only (2026).

**Multi-shot consistent video** (characters/worlds that persist across
generations): design anchors with Nano Banana Pro → fal CDN → Seedance 2.0
`reference-to-video` with `@ImageN` refs + free native audio. Full verified
pipeline: `~/sensory-engine/recipes/video-consistency-seeding.md`.
