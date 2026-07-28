# Sensory Engine — CAPABILITIES

Built and gauntlet-verified **2026-07-26** on macOS 26.2 (arm64, 16 cores, 64 GB).
Everything below was **executed on this machine**, not assumed. Total footprint
~1.4 GB (venv + models). Prime directive holds: **every PASS below was achieved
with ZERO API keys.**

## Acceptance gauntlet (bin/run-gauntlet.sh — GREEN 2026-07-26)

| Test | Status | Evidence |
|---|---|---|
| T01 video see+reshape | PASS | 6-tile timestamped sheet 1952x572; 9:16 1080x1920 yuv420p faststart; GIF 72 frames 821 KB |
| T02 cutout→vector | PASS | rembg alpha cutout, corners transparent; mono+color SVG valid w/ viewBox; 1024px renders clean |
| T03 web ladder | PASS | exact 480/960/1600 WebP+JPEG; 432 KB total vs 64.4 MB master; 9 planted GPS keys → 0 in outputs |
| T04 OG card | PASS | 1200x630, Inter, crush −86% |
| T05 print pack | PASS | CMYK 2625x3375 @300dpi TIFF; crop marks rasterized+detected; gs PDF/X-3 with OutputIntent |
| T06 deck+doc | PASS | full-bleed slide 0.00% edge letterbox; contained slide + docx image aspect delta ≤0.17% |
| T07 interpretation | PASS | OCR sentinel exact; duration ±0.5s; GPS stripped orientation baked; "kingfisher" transcribed |
| T08 generation | PASS | free lane 512x512 real image, visually verified; all paid rails correctly dormant |
| T09 AI edit loop | **PASS at $0** (2026-07-27) | local instruct-pix2pix "make it blue": red→blue dominance in 17s; Gemini/OpenAI now bonus rails |
| T10 idempotence | PASS | setup.sh re-run exit 0, no re-downloads, audit zero-MISSING |

Re-run anytime: `bash ~/sensory-engine/bin/run-gauntlet.sh` (report lands in
`assets/test/gauntlet/gauntlet-report.md`). Audit diff: `assets/test/audit-before.txt`
(23 tools missing) → `audit-after.txt` (0 missing).

## Organs (all free, local, verified versions)

| Organ | Version | Notes |
|---|---|---|
| ffmpeg/ffprobe | 8.1.2 (brew) | **NO drawtext, NO libass** — use ffmpeg-full for those; libvmaf present |
| ffmpeg-full/ffprobe-full | 8.1.2 static | `$FFMPEG_FULL` — drawtext+libass+aac_at+libvmaf, zero brew dylibs, sha256-pinned |
| ImageMagick | 7.1.2-27 Q16-HDRI | `magick` (IM7, not IM6); freetype OK since −27; no PDF policy block |
| vips | 8.18.4 | streams big images; 3x faster + 8-bit thumbs vs magick |
| exiftool | 13.55 | forensics `-json -g1`; numeric writes need `-Tag#=` |
| ghostscript | 10.07.1 | PDF/X needs `--permit-file-read` |
| poppler (pdftoppm) | 26.07.0 | the PDF→pixels lane |
| mupdf (mutool) | 1.28.0 | PDF inspection; OutputIntents via `mutool show`, 1-based paths |
| tesseract | 5.5.2 | eng/osd/snum only; appends .txt/.tsv itself |
| LibreOffice (soffice) | 26.2.5.2 | headless pptx/docx→pdf; isolate profile per run |
| WeasyPrint | 69.0 (venv module) | brew CLI broken (pyexpat); run `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python -m weasyprint` |
| pandoc | 3.10.1 | `--pdf-engine=weasyprint` (no LaTeX installed) |
| potrace 1.16 / vtracer 0.6.15 | | vtracer ONLY via `bin/vtracer-convert` (3.13 sidecar — segfaults on 3.14) |
| rembg | 2.0.77 | u2net cached (~176 MB, ~/.u2net) |
| faster-whisper | 1.2.1 | tiny int8 cached; lazy segment generator |
| playwright | 1.61.0 | drives system Chrome `channel="chrome"` — no browser download |
| sharp-cli 5.2.0 / svgo 4.0.2 | | binary is `sharp`; svgo 4 keeps viewBox by default |
| mozjpeg | 4.1.5 | `bin/mozcjpeg` symlink; PPM/BMP input only; −36% vs magick at equal PSNR |
| pngquant 3.0.3 / oxipng 10.1.1 / gifsicle 1.96 / jpegoptim 1.5.6 | | crush chain −93% on test PNG |
| librsvg 2.62.3 / qrencode 4.1.1 / cwebp 1.6.0 / libheif 1.23.1 | | QR scan-back via venv cv2 |
| python venv | 3.14.2 | + pillow 12.3, numpy 2.5.1, opencv 5.0, onnxruntime 1.28, scenedetect 0.7.1, python-docx 1.2, python-pptx 1.0.2, yt-dlp, defusedxml |
| sidecar venv | 3.13.14 | vtracer only (cross-installed — pip cannot run under brew 3.13 on this OS) |
| fonts | Inter 4.1 (cask) | ~/Library/Fonts; Arial family at $SENSORY_FONT for magick |

## Rails — SOTA MODE ACTIVE since 2026-07-28 (keys in ~/sensory-engine/.env, chmod 600)

**LIVE (all smoke-tested with real generations):**
- **Gemini** (paid billing ON) — Nano Banana Pro editing (proven blue-dominant edit
  B=0.69 in gauntlet T09 bonus), Veo 3.1 video, Lyria 3 music, free vision/TTS tiers
- **fal** (pay-as-you-go, budget-capped) — Kling 3.0, Seedance 2.0, FLUX.2, upscalers;
  schnell smoke 4s; MCP `fal-ai` wired
- **ElevenLabs** (Starter $5/mo — commercial license + cloning; 40k chars/mo; upgrade
  to Creator when quota pinches) — TTS smoke transcript-verified; MCP `elevenlabs` wired
- **Cloudflare** — free FLUX-schnell 10k neurons/day; now gen-image.sh's preferred lane
  (NOTE: CF ignores size params, always 1024 — gen-image.sh resizes to honor its contract)
- **Groq** — free 8h/day whisper ASR + Orpheus TTS (needed one-time terms acceptance
  in their console) · **HF** (MCP wired) · **Deepgram** ($200 credit) · **AssemblyAI**
  (185h) · **AcoustID** · **Freesound**
- **Pollinations** — still the zero-key fallback lane, no account at all

**DORMANT:** OpenAI (GPT Image 2 — buy when top-1 raw gen matters; Sora API dies
2026-09-24, never wire), BFL direct, Runway (buy for v2v editing), Stability,
Replicate, Together, **BytePlus (deferred — the Seedance day-one lane, see
SOTA-SETUP.md)**, Cartesia (realtime TTS slot).

**Perishable facts (discovered 2026-07-26 — re-verify at use time):** model IDs
drift; ALWAYS list-models first (`gen-image-rails.sh` does). Gemini image
generation is API-paid-only; its free tier is vision. Higgsfield MCP is
browser-OAuth-only — skip headless.

# AUDITORY ENGINE (part 2 — hearing & voice, verified 2026-07-27)

Root: `~/sensory-engine/audio/`. **All eleven gauntlet tests GREEN with zero
keys** (`audio/bin/run-gauntlet.sh`). Footprint: ~9 GB (three venvs + models).

## Auditory gauntlet (GREEN 2026-07-27)

| Test | Status | Evidence |
|---|---|---|
| T01 speak→hear | PASS | piper→whisper 12/12 content words, lang=en |
| T02 loudness | PASS | two-pass → −15.7 LUFS, TP −1.8, normalization_type=linear |
| T03 ducking | PASS | 20.000s mix; 8.14 dB duck vs un-ducked control |
| T04 silence surgery | PASS | detect ±0.0001s of truth; remove → 6.514s |
| T05 see-the-sound | PASS | gap found at 4.001–5.000s; 60 Hz FFT peak +63 dB; visually confirmed on spectrogram |
| T06 compose→analyze | PASS | essentia 120.19 BPM / C major 0.92 / 8 onsets |
| T07 stems | PASS | demucs 7s wall; vocals 12/12 words, no_vocals 0/12 |
| T08 denoise ladder | PASS | calibrated SNR 0 dB; noisereduce rescued 5→14/14 words |
| T09 packaging | PASS | mp3 CHAP ±3ms, m4b 3 chapters, waveform PNG+JSON |
| T10 captioned audiogram | PASS | h264/yuv420p/aac, captions visually confirmed |
| T11 rails | PASS | 10/10 DORMANT + suno NOT-WIREABLE, exit 0 |

## Audio organs (verified versions + measured speeds)
sox 14.4.2 (`-b 16` canon) · opus-tools 0.2 · fluid-synth 2.5.7 (formula is
`fluid-synth`; FluidR3 GM2-2 148MB MIT at `$SOUNDFONT` — keymusician URL is
DEAD, osuosl musescore mirror works) · chromaprint fpcalc 1.6 (needs ≥3-4s) ·
aubio 0.4.9 CLIs · whisper-cli 1.9.1 + ggml-base.en (verbatim fixture transcript
in ~2s) · audiowaveform 1.10.3 (source-built from bbc tap) · rubberband CLI ·
uv 0.11.32 · RNNoise sh.rnnn 297KB (works with ffmpeg arnndn).
**`.venv-audio`** (3.14): pydub librosa 0.11 soundfile pedalboard 0.9.24
noisereduce mutagen eyed3 mido feedgen edge-tts 7.2.8 faster-whisper essentia
2.1b6 (surprise cp314 wheel) piper-tts 1.6 (~5x RT) kokoro-onnx 0.4.7 (~4.5x RT).
**`.venv-torch`** (3.14): torch 2.13 (plain PyPI = CPU+MPS; Linux cpu-index rule
does NOT apply) torchaudio demucs 4.1 (FASTER than realtime: 20s in 7-10s)
pyannote.audio 4.0.7 (ungated `pyannote-community/…community-1`, HF_HUB_OFFLINE=1)
panns-inference (wget→curl workaround, assets in ~/panns_data) transformers
5.14.1 + musicgen-small (~4x slower than RT, CC-BY-NC).
**`.venv-chatterbox`** (uv 3.13): chatterbox-tts 0.1.7 — needs setuptools<81
(perth watermarker) + numba≥0.61 pins; pins transformers 5.2.0 which BREAKS
musicgen → separate venv forever. Cloning verified; warm ~1x RT; MPS needs
`norm_loudness=False`.
**Formerly deferred — RESOLVED in the 2026-07-27 fix pass:**
- basic-pitch: POLYPHONIC audio→MIDI now live via a py3.11 uv sidecar
  (`audio/.venv-basicpitch`, setup.d/56-basicpitch.sh; tf-macos only required
  >3.11). `audio2midi.py --engine basicpitch|pyin` — chords C 3/3, F 2/3, G 3/3
  where pyin scores 0-1/3; monophonic regression 8/8 both engines.
- fdkaac 1.0.8: the formula is **`fdk-aac-encoder`** (not "fdkaac"; Zlib).
  Adds HE-AAC `-p 5` / HE-AACv2 `-p 29` low-bitrate voice lane; `-b` is
  bits/s (128000, not "128k"). `aac_at` remains canon for AAC-LC.
- RNNoise default is now `bd.rnnn` (beguiling-drafter, won 3-model A/B; fixes
  sh.rnnn's fricative-chewing at light noise — 14/14 words at 10dB SNR; sh kept
  alongside, lq.rnnn on disk as the documented loser).
- Piper default narrator voice is `en_US-ljspeech-high` (public-domain LJSpeech,
  trained from scratch — commercial-clean; 100% ASR word recovery, ~5x RT).
  lessac = drafts only (Blizzard). Voice-card 'license' describes the DATASET —
  check lineage (joe says CC0 but is finetuned from lessac).

## Audio rails: 7 LIVE / 3 DORMANT since 2026-07-28 (probe: `audio/bin/rails.sh status`; gauntlet T11: LIVE=7 DORMANT=3 FAIL=0)
Groq (free 8h/day whisper + Orpheus TTS) · Gemini (audio Q&A + free flash TTS,
base64-PCM-in-JSON decode chain) · ElevenLabs (10k credits/mo free, GET /v1/user
first — datacenter-IP auto-disable risk; /v1/music is credit-torching paid) ·
OpenAI · Deepgram ($200 no-card) · AssemblyAI (185h free) · Stability ·
Replicate · AcoustID (free) · Freesound (free). **Suno: NOT WIREABLE** (no
public API; all "suno-api" packages are ToS scrapers). Details: `audio/RAILS.md`.

## Licensing ledger
`audio/LICENSES.md` + `$AUDIO_LEDGER` TSV (every generated asset gets a row).
Commercial-safe lanes: mido/fluidsynth music, sox SFX, Kokoro, Chatterbox
(watermarked). Non-commercial: MusicGen (CC-BY-NC), XTTS-v2, ElevenLabs-free,
BBC SFX. Pre-ship check: `awk -F'\t' '$6=="no"' $AUDIO_LEDGER`.

## Field notes (the expensive lessons — full detail in project CLAUDE.md and recipes/)
1. Homebrew dependency upgrades can break linked bottles mid-session (jpeg-xl
   0.11→0.12 killed ffmpeg until `brew reinstall ffmpeg`).
2. macOS 26.2 system libexpat is older than brew bottles expect → brew
   python@3.13 pip and brew weasyprint CLI both die on
   `_XML_SetAllocTrackerActivationThreshold`.
3. vtracer's PyO3 wheel: import-OK, call-SIGSEGV on CPython 3.14 arm64 — health
   checks must exercise a REAL call, not an import.
4. `-auto-orient` BEFORE `exiftool -all=`, or pixels stay sideways forever.
5. FOGRA39: eci.org downloads are dead (HTML placeholders) but the REAL profile
   now lives at `assets/icc/ISOcoated_v2_bas.ICC` (Debian icc-profiles-free,
   basICColor build, sha256-pinned) — print-pack prefers it; Generic CMYK is
   the fallback.
6. `grep -q` + `set -o pipefail` = spurious SIGPIPE failures in test scripts.
7. realfavicon: fixed via `bin/realfavicon-fixed` (`node-tools/` with svgdom
   pinned 0.1.19 — the crash was svgdom's strict serializer, NOT Node 26;
   `SHARP_IGNORE_GLOBAL_LIBVIPS=1` needed for npm install). sharp/magick set
   remains fallback. Note: 0.8.4 emits favicon-96x96.png, no 32px PNG (32px
   lives inside favicon.ico).
8. See-edit-see: `bin/see.sh` renders anything to readable pixels; nothing ships unseen.

## Fix pass 2026-07-27 (FIXPLAN.md executed — 9/9 DONE)
- **bin/smoke.sh** — 9-check brew-breakage canary (~3s), wired into
  setup.d/99-smoke.sh and both gauntlet pre-flights. Negative path proven.
- **bin/ffmpeg-full / ffprobe-full** — static martin-riedl 8.1.2
  ($FFMPEG_FULL/$FFPROBE_FULL): drawtext YES, subtitles/libass YES, aac_at YES,
  libvmaf YES, ZERO brew dylibs (otool-verified). sha256-pinned download; never
  switch the module to /latest. Real drawtext + 2-cue libass burns Read as pixels.
- **bin/edit-image.sh** — the $0 AI-EDIT lane: instruct-pix2pix fp16 on MPS
  (deterministic seed, ~12s/512px warm, 2.0GB pre-cached by setup.d/57-edit-lane.sh,
  loads from snapshot dir — offline-capable). T09 now PASSES keyless; Gemini/
  OpenAI are bonus quality rails. Pollinations' `image` param is silently
  IGNORED anonymously (HTTP 200 text2img) — never an edit path.
- **.venv-torch diffusers 0.39.0** (0.29 import-broken vs transformers 5.14);
  musicgen + demucs regression-verified after the upgrade.
