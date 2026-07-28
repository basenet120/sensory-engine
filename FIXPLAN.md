# FIXPLAN — open issues, triaged (research verified 2026-07-27)

> **EXECUTED 2026-07-27 — 9/9 DONE.** One resume was needed (a network blip
> killed 4 agents mid-run; all completed on retry with verify-and-complete).
> Outcomes: smoke.sh canary live + wired into both gauntlets · fdkaac via
> `fdk-aac-encoder` (HE-AAC proven) · ffmpeg-full static installed (drawtext +
> libass burns Read as pixels, zero brew dylibs) · basic-pitch polyphonic
> sidecar (chords 3/3-2/3-3/3 vs pyin 0-1/3) · realfavicon fixed (svgdom 0.1.19
> pin) · real FOGRA39 profile installed + PDF/X re-verified · T09 rewritten to
> PASS at $0 via local instruct-pix2pix · RNNoise default → bd.rnnn (A/B won) ·
> Piper commercial default → en_US-ljspeech-high (joe's "CC0" is Blizzard-lineage
> — rejected). Docs folded into CLAUDE.md + CAPABILITIES.md. Gauntlet re-runs
> recorded in the respective gauntlet-report.md files.

Every verdict below is evidence-based: each fix candidate was probed in scratch
(binaries downloaded and run, venvs built, models exercised) without touching the
engine. Execution order = the waves below. Acceptance for the whole plan: both
gauntlets re-run GREEN, plus the new/changed tests listed per item.

## Wave 1 — guards & trivial wins (~1h total, near-zero risk)

### 1. Brew-breakage canary — `bin/smoke.sh` (S, ~30 min)
The jpeg-xl→ffmpeg dylib breakage bit twice; nothing detects it today.
- New `bin/smoke.sh`: 8 dry-run-verified checks (~5s total): ffmpeg lavfi null
  render, ffprobe, magick freetype annotate (explicit `-font $SENSORY_FONT` or it
  false-negatives forever), venv weasyprint import (with DYLD fallback path),
  `.venv313` vtracer import, soffice --version, sox, fluidsynth. Print the first
  dyld stderr line on failure (it names the missing dylib). Exit = failure count.
- Hook: `setup.d/99-smoke.sh` (setup.sh aggregates failures already) + CLAUDE.md
  machine-truth edit ("after ANY brew session run bin/smoke.sh") + optional
  pre-flight call in both run-gauntlet.sh scripts.
- Rollback: delete two files.

### 2. fdkaac CLI — premise was wrong, formula exists (S, ~10 min)
`brew search` shows **`fdk-aac-encoder`** (nu774/fdkaac 1.0.8, Zlib license,
arm64_tahoe bottle; the install lane searched the wrong name "fdkaac").
- `brew install fdk-aac-encoder`, then run smoke.sh (brew-upgrade risk doctrine).
- Add to formats.md encoder table (aac_at stays canon; fdkaac adds HE-AAC).
- Rollback: `brew uninstall fdk-aac-encoder`.

## Wave 2 — capability restores (~2.5h total, low risk)

### 3. Full-featured ffmpeg as a SECOND binary (S, ~30 min)
Verified in scratch: martin-riedl static ffmpeg 8.1.2 arm64
(`/download/macos/arm64/1783011502_8.1.2/ffmpeg.zip`, sha256
`ef1aa60006c7…d0ac2c3c`, 28.2MB) **has drawtext + libass + aac_at + libvmaf**, ran
a real drawtext render, and `otool -L` shows ZERO brew dylibs — immune to issue #1's
breakage class. homebrew-ffmpeg tap is disqualified (requires uninstalling core ffmpeg).
- `setup.d/15-ffmpeg-full.sh`: download pinned versioned URL (+ffprobe.zip) →
  `bin/ffmpeg-full` / `bin/ffprobe-full`, assert `-filters` shows drawtext.
- `env.sh`: export `FFMPEG_FULL`/`FFPROBE_FULL` when present.
- Recipes stay on brew ffmpeg; text/subtitle recipes gain the one-filter
  `$FFMPEG_FULL` alternative; magick lane remains documented fallback.
- CLAUDE.md truth updated. Rollback: delete binaries + module + 3 env lines.

### 4. basic-pitch polyphonic audio→MIDI sidecar (S, ~30 min)
Probed end-to-end: on **Python 3.11** (uv-managed) basic-pitch installs clean —
tf-macos is only required for >3.11, coremltools has wheels there — and produced
a real .mid on arm64 CPU in scratch.
- `audio/setup.d`-pattern module: `uv venv --python 3.11 audio/.venv-basicpitch`
  + `uv pip install basic-pitch "setuptools<81"`; idempotent functional check.
- Wire into `audio/bin/audio2midi.py`: basic-pitch = polyphonic rung,
  librosa/pyin stays as the zero-extra-venv monophonic rung.
- Acceptance: the audio2midi round-trip loop (8/8 pitch classes) + one polyphonic
  chord test the pyin lane cannot pass.

### 5. realfavicon — svgdom pin, not Node downgrade (S, ~40 min)
Root-caused in scratch: crash reproduces on Node 22 too — "Node 26" diagnosis was
WRONG. Real cause: svgdom's newer spec-strict serializer; realfavicon targets
svgdom ^0.1.19.
- Wrap realfavicon in an engine-owned package.json with
  `"overrides": {"svgdom": "0.1.19"}`; re-run the favicon recipe end-to-end.
- Keep sharp/magick fallback documented; correct the gotcha in web-favicon.md and
  CAPABILITIES.md ("Node 26" → "svgdom serializer regression, pinned").

### 6. Real FOGRA39 profile (S, ~25 min)
eci.org still serves HTML placeholders (re-confirmed). Verified alternative:
Debian **main** `icc-profiles-free_2.4_all.deb` (DFSG-free/redistributable,
basICColor printing2009 set) contains `ISOcoated_v2_bas.ICC` — same FOGRA39
characterization data, Zlib-licensed build.
- Fetch + extract into `assets/icc/`, new fallback chain: ISOcoated_v2_bas.ICC →
  Generic CMYK → gs default_cmyk; update print-cmyk.md + PDFX_def.ps OutputCondition.
- Note: numbers differ slightly from ECI's own build — same characterization,
  different vendor build; fine for print-shop compliance, record in recipe.

## Wave 3 — quality & licensing upgrades (~2-3h total)

### 7. T09 gains a real $0 no-key AI-edit lane (M, ~1-2h)
Verified end-to-end in scratch: **timbrooks/instruct-pix2pix on MPS** edited the
engine's own red-cube image → blue (before R=0.764>B=0.357; after B=0.816>R=0.493 —
passes T09's exact assertion), 15 steps @512px in 11-15s after an 80s first load.
diffusers 0.39.0 verified compatible at runtime with the venv's pinned
transformers 5.14.1 (0.29 is import-broken against it). Pollinations is NOT a
path: anonymous lane silently ignores the `image` param (probed — HTTP 200 but
pure text2img; kontext/nanobanana are credit-gated).
- `pip install -U diffusers` in `.venv-torch` (only mutation; musicgen re-verified after).
- New `bin/edit-image.sh "instruction" in.png out.png` (EulerAncestral, fp16
  variant → ~2.6GB cache, image_guidance_scale 1.5; SSL_CERT_FILE per doctrine).
- Pre-cache the model in a setup.d module (offline-capable, panns doctrine).
- Rewrite T09: local lane must PASS at $0; Gemini/OpenAI stay as keyed quality rails.
- New machine truths: the Pollinations image-param trap; diffusers/transformers compat.

### 8. RNNoise model A/B (S-M, ~45 min)
sh.rnnn (general-purpose) chews fricatives. Repo enumerated: best candidates for
the speech case are **beguiling-drafter** (voice+noise targeted) and
**leavened-quisling** (voice-specific). Both ~300KB, drop-in arnndn args.
- A/B against sh.rnnn with the existing master-denoise.md harness (word recovery +
  tail RMS at the calibrated 0dB SNR fixture). Winner becomes `$RNNN_MODEL`
  default; losers documented. If nothing beats sh.rnnn, keep it and record numbers.

### 9. Commercially-clean default Piper voice (S, ~30 min)
lessac voice = Blizzard 2013 license (murky for commercial). Verified from voice
cards: **en_US-ljspeech-high** (public-domain LJSpeech data) and **en_US-joe-medium**
are the clean candidates.
- Download both, screening render (verify_audio + ASR round-trip + spectrogram),
  winner becomes the documented commercial-default in audio-speak skill +
  LICENSES.md; lessac stays for non-commercial drafts.

## Won't fix (evidence says stop)
- **ffmpeg rubberband filter**: no prebuilt ships it (verified absent in static
  builds + conda-forge); rubberband CLI 4.0 lane is proven. Self-compile only if
  a task ever truly needs it in-graph.
- **libfdk_aac inside ffmpeg**: license-nonfree, no distributor ships it;
  `aac_at` is canon (and fdkaac CLI arrives via item 2).

## Acceptance for the whole plan
1. `bin/smoke.sh` exits 0; both gauntlets re-run GREEN (image incl. a rewritten
   T09 now PASSing at $0; audio unchanged).
2. New capabilities each carry a recipe/gauntlet-grade proof (polyphonic MIDI,
   ffmpeg-full drawtext render, realfavicon end-to-end, FOGRA39 conversion).
3. CAPABILITIES.md + CLAUDE.md updated (premise corrections included: fdkaac
   formula name, realfavicon root cause, Pollinations image-param trap).
