# Sensory Engine

**A complete media production system — see · edit · generate · integrate —
built, tested, and operated autonomously by an AI agent (Claude) on a single
Mac, over three days in July 2026.**

Every capability in this repo was installed, probed, broken, fixed, and then
locked in by an acceptance gauntlet before being documented. The docs describe
what was *measured on this machine*, not what vendor pages claim.

▶ **Watch the engine introduce itself** (both films produced end-to-end by the
engine — scripted, shot, scored, narrated, mixed, captioned, and QC'd by the
system they advertise): see the **[Releases](../../releases)** page for
`sensory-engine-capabilities.mp4` (60s explainer) and
`the-keeper-of-the-foundry.mp4` (73s — one character held consistent across
six independent AI video generations, seeded from four still images).

## What it does

| Verb | Capabilities |
|---|---|
| **See** | any media → readable pixels/text: video→timestamped contact sheets, PDF/pptx/docx→pages, audio→transcripts+spectrograms, OCR w/ coordinates, EXIF/provenance forensics, scene detection, speaker diarization, BPM/key, 527-class sound ID |
| **Edit** | background removal→vector, crush chains (−93% PNG), stem separation (faster than realtime), broadcast loudness mastering, denoise ladders, sidechain ducking, silence surgery, time/pitch |
| **Generate** | images (free lane + FLUX/Nano-Banana-class rails), video (Veo/Seedance/Kling with reference-driven character consistency), music (MIDI→fluidsynth at $0, Lyria-class rails), TTS/voice cloning, long-form narration with crash-resume |
| **Integrate** | responsive srcset ladders, OG cards, favicons, docx/pptx with correct full-bleed math, print-ready CMYK/PDF-X with real FOGRA39, podcasts with sample-accurate chapters + RSS, audiobooks, captioned audiograms |
| **Direct** (previz) | Blender blockout scenes as *control signals*: JSON spec → clay renders in seconds → reference-video motion transfer or depth-locked generation |

## Design doctrine
- **$0 first.** Everything works with zero API keys (the free/local lane).
  Paid rails are pre-wired but dormant until their env var exists.
- **Nothing ships unseen.** Every visual output is rendered back to pixels and
  read; every audio output is verified by transcript/loudness numbers — never
  by ear (`bin/see.sh`, `audio/bin/verify_audio.sh`).
- **Verified truth over vendor claims.** `CAPABILITIES.md` and `recipes/*.md`
  contain only commands that were executed here — including the cases where
  official docs were wrong (e.g. Veo's reference-image request shape).
- **Acceptance gauntlets.** `bin/run-gauntlet.sh` (11 image/design tests) and
  `audio/bin/run-gauntlet.sh` (11 audio tests) must pass keyless.
- **Cost discipline, learned honestly.** Real measured $/s tables for video
  rails (`RAILS.md`), a draft→hero ladder, and the "units are not dollars"
  rule that a $47 surprise paid for.
- **License ledger.** Every generated asset gets a provenance/license row;
  non-commercial lanes (e.g. MusicGen) are flagged at generation time.

## Quickstart (macOS arm64)
```bash
git clone <this-repo> ~/sensory-engine   # path matters: scripts assume ~/sensory-engine
cd ~/sensory-engine
./setup.sh                                # idempotent; installs brew/pip/npm organs + models
bin/run-gauntlet.sh                       # image/design acceptance (keyless)
audio/bin/run-gauntlet.sh                 # audio acceptance (keyless)
```
Add paid rails later: `cp .env.template .env`, fill in only the keys you have
(`chmod 600 .env`), then `bin/activate-rails.sh` / `audio/bin/rails.sh status`.
**`.env` is gitignored — keys never enter this repo.**

## Map
`CLAUDE.md` — the operating manual (machine truths, escalation ladders) ·
`CAPABILITIES.md` — verified inventory + gauntlet results · `RAILS.md` +
`audio/RAILS.md` — every rail with activation + measured pricing ·
`recipes/` — 30+ verified one-liners · `previz/` — Blender blockout layer ·
`FIXPLAN.md` / `BLENDER-PLAN.md` / `SOTA-SETUP.md` — the planning documents
the agent wrote and executed · `.claude/skills/` — the eight skills that wrap
the verbs for Claude Code sessions.

## Provenance & licensing notes
Showcase media includes output from Google models (SynthID-watermarked),
ElevenLabs (paid-tier commercial license), and Kling/Seedance via fal
(commercial terms per provider). Repo code: © the repo owner; **no open-source
license has been chosen yet** — open an issue if you need one clarified.
