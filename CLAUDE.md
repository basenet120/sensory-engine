# Sensory Engine — operating manual

State-of-the-art image/video **see · edit · generate · integrate** system.
Engine root: `~/sensory-engine/` (never move it into this dir — this path has a
space, scripts break). Built & verified 2026-07-26 on macOS 26.2 arm64.
**Prime directive: everything works at $0.** Paid rails stay dormant until their
env key exists.

## Start here
- `. "$HOME/sensory-engine/bin/env.sh"` before any media work (sets `$IM`, venv
  PATH, `$SOFFICE`, `$SENSORY_FONT`).
- Four verbs are project skills: `sensory-see`, `sensory-edit`,
  `sensory-generate`, `sensory-integrate`. Use them.
- What works + versions + gauntlet results: `~/sensory-engine/CAPABILITIES.md`.
- Verified one-liners: `~/sensory-engine/recipes/*.md` — trust these over memory;
  every command in them was executed on this machine.
- Setup is idempotent: `~/sensory-engine/setup.sh` (modules in `setup.d/`).
- Acceptance: `~/sensory-engine/bin/run-gauntlet.sh` (tests in `gauntlet.d/`;
  T1–T7 must pass with zero keys).

## Escalation ladder (log which rung you used)
local CLI tool → free API lane (Pollinations; Cloudflare/HF/Groq/Gemini-vision if
those free keys exist) → paid rail (ONLY if key present AND free lane genuinely
can't). Probe keys with `bin/activate-rails.sh`, never assume. Rails doc:
`~/sensory-engine/RAILS.md`.

## Machine truths (verified, will bite you)
- **ImageMagick 7** (`magick`), NOT IM6 — the Ubuntu-spec `convert` assumption is
  flipped here; legacy names exist as shims. No PDF policy restriction. 16-bit
  sources: add `-depth 8` for thumbs/palettes or files triple in size.
- **brew ffmpeg has NO drawtext and NO libass** — for those use `$FFMPEG_FULL`
  (`bin/ffmpeg-full`, static martin-riedl 8.1.2, sha256-pinned by
  `setup.d/15-ffmpeg-full.sh`; drawtext+libass+aac_at+libvmaf, links ZERO brew
  dylibs so brew upgrades cannot break it). brew ffmpeg stays default for
  everything else; the magick-overlay lane remains the fallback. drawtext:
  `fontfile=` takes a path (`$SENSORY_FONT`), and `%{pts\\:hms}` needs the
  double backslash inside double quotes. libvmaf IS present in both.
- **vtracer segfaults on Python 3.14** (crash-dialog storm) — only call
  `bin/vtracer-convert` (3.13 sidecar `.venv313`). Never pip-install vtracer into
  `.venv`; `setup.d/20-python.sh` removes it.
- **brew python@3.13 pip is broken on macOS 26.2** (pyexpat ↔ system libexpat
  symbol gap) — the sidecar is populated by cross-install from `.venv`'s pip
  (`--python-version 3.13 --target`); same root cause breaks brew's weasyprint
  CLI → run WeasyPrint as venv module with
  `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`.
- **Brew upgrades break linked bottles**: installing formulae auto-upgraded
  jpeg-xl and broke ffmpeg's dylib until `brew reinstall ffmpeg`. After ANY brew
  session run `bin/smoke.sh` (9-check dylib canary, ~3s; exit = failure count;
  FAIL lines name the missing dylib). Both run-gauntlet.sh scripts run it as a
  pre-flight and abort if it fails.
- mozcjpeg = `~/sensory-engine/bin/mozcjpeg` (keg-only symlink); input PPM/BMP
  only — pipe `magick in ppm:-`; PPM silently drops alpha/EXIF/ICC.
- soffice: always `-env:UserInstallation=file:///tmp/lo-$$` (concurrent
  instances collide); output PDF named after input basename — clobbers silently.
- `magick compare -metric SSIM` prints DISTORTION (0=identical) on stderr with
  nonzero exit; use `-metric PSNR` for assertions. `montage` needs explicit
  `-font` even without labels.
- EXIF strip order is load-bearing: `magick -auto-orient` (or `vips autorot`)
  BEFORE `exiftool -all=`, else pixels stay sideways forever; `-all=` also drops
  ICC — re-embed for print. Orientation writes need `-Orientation#=6` (numeric).
- Every social/web MP4: `-pix_fmt yuv420p -movflags +faststart`. GIFs: palettegen/
  paletteuse split + gifsicle, never naive. Big images (50MP+): vips, never IM.
- python-docx/pptx: pass exactly ONE of width/height to `add_picture` — both
  distorts. Full-bleed pptx: `scale = max(slide_w/img_w, slide_h/img_h)`, EMU
  via `Inches()`/`Emu()` (914400/in).
- Print: 300 DPI is pixels (Letter+0.125in bleed = 2625x3375). CMYK via
  two-profile chain (sRGB.icc → CMYK.icc), NEVER bare `-colorspace CMYK`.
  FOGRA39 is PRESENT locally: `assets/icc/ISOcoated_v2_bas.ICC` (basICColor
  build of ISO Coated v2, from Debian icc-profiles-free — eci.org's downloads
  are dead HTML placeholders). Chain: ISOcoated_v2_bas → Generic CMYK →
  gs default_cmyk. gs 10.x needs `--permit-file-read=<icc dir>` for PDF/X;
  `assets/icc/PDFX_def.ps` is EDITED (absolute ICC path, FOGRA39 intent) —
  don't re-copy the sample.
- Playwright drives system Chrome (`channel="chrome"`, headless) — no browser
  download; `await document.fonts.ready` before screenshots.
- Contact sheets: ≤2000px long edge, ≤4x4 tiles @480px; scene-select can return
  ZERO frames on continuous motion — fixed-fps fallback mandatory.
- tesseract appends .txt/.tsv to the output stem itself; brew build ships only
  eng/osd/snum.
- realfavicon: use `bin/realfavicon-fixed` (engine-owned `node-tools/` install
  with svgdom pinned 0.1.19 — the crash was a svgdom strict-serializer
  regression, NOT Node 26; reproduces on Node 22 too). npm install there needs
  `SHARP_IGNORE_GLOBAL_LIBVIPS=1`. sharp/magick set remains the fallback
  (`recipes/web-favicon.md`).
- Pollinations: identical prompt+params = immutable edge-cache hit (~1s); vary
  prompt for fresh output; always `magick identify` the response. The anonymous
  lane silently IGNORES the `image` param — HTTP 200 but pure text2img; it is
  NOT an editing path. Local $0 editing = `bin/edit-image.sh` (instruct-pix2pix
  on MPS, deterministic seed, ~12s/512px after 80s first load).

## Previz layer (Blender blockouts → AI-video control, built 2026-07-28)
- `previz/bin/previz-render spec.json outdir/` — JSON scene spec → Clay Box
  blockout render (Blender 5.2 LTS headless; schema `previz/spec-schema.md`,
  recipe `recipes/previz-blockout.md`). Workbench renders are near-free
  (120f@704² ≈ 5s) — iterate composition BEFORE any paid generation.
- Blender 5.2 truths (proven): AgX default view transform DESATURATES flat ID
  colors — builder forces `view_transform='Standard'`; engine enum is dynamic —
  probe by try-assignment (ids: BLENDER_WORKBENCH/BLENDER_EEVEE/CYCLES);
  Workbench ignores scene lights + reads material.diffuse_color; Cycles-Metal
  first render ≈104s (kernel compile), warm = seconds; Blender exits 0 on
  python exceptions — builder os._exit(1)s.
- Control lanes: Seedance ref-to-video `video_urls` = motion/camera transfer;
  Wan VACE `/depth` (`preprocess=true`, `match_input_num_frames/fps=true`) =
  geometry lock, 720p max. NB Pro styled-keyframe bridge keeps identity/order/
  camera but drifts PROPORTIONS (measured PSNR ~15dB) — lock geometry via the
  video refs, not the styled still.

## Cost guardrails (when keys appear)
One image not four · `quality: low`/schnell-class for smoke tests · queue+poll,
never sync, for video · **discover model IDs at runtime via list-models — never
hardcode** (IDs drift; treat any written ID as perishable) · BFL signed URLs die
in ~10 min — download immediately · Google media carries SynthID — flag in print.
- **UNITS ARE NOT DOLLARS** (learned at $47, then decoded): fal "unit" = 1000
  Seedance video tokens; **cost/s = W×H×24/1024/1000 × unit_price** → 1080p
  $0.68/s, 720p $0.30/s (fast ×0.8, mini ×0.5). Audio FREE; ref-video input
  seconds bill at 0.6× output rate. Full table + BytePlus first-party prices
  (1080p $0.374 PAYG / $0.21 pack — 2-3× cheaper than fal): RAILS.md. For any
  NEW endpoint: decode the formula or run one min-length probe and reconcile
  against the dashboard before scaling.
- **Video ladder (settled 2026-07-28, all probed):** previz blockout ($0) →
  Seedance mini 480p drafts ($0.072/s) → **Veo 3.1 Fast ingredients = DEFAULT
  character-consistent lane** ($0.10/s, ~95% of Seedance identity, native
  audio; docs are WRONG: refs need `bytesBase64Encoded` + numeric
  durationSeconds=8, per video-consistency-seeding.md; prop refs insert
  LITERALLY at scale — character/env refs only) → Seedance std hero shots via
  BytePlus ($0.21-0.37/s, never fal's $0.68) → Wan VACE /depth for geometry
  lock. Veo CANNOT ingest arbitrary video (extends Veo output only) — motion
  transfer stays Seedance/VACE.

## See-edit-see (iron rule)
Never ship a visual artifact you haven't Read as pixels: web→Playwright shot,
PDF→pdftoppm, pptx/docx→soffice→pdftoppm, video→contact sheet, SVG→rsvg-convert.
`bin/see.sh <anything>` does the conversion for you.

# Auditory Engine (part 2 — hearing & voice, built 2026-07-27)

Audio root: `~/sensory-engine/audio/` (recipes/, bin/, gauntlet.d/, assets/).
Source `. "$HOME/sensory-engine/audio/bin/env.sh"` (layers on the image env;
sets `$VENV_AUDIO`, `$VENV_TORCH`, `$RNNN_MODEL`, `$SOUNDFONT`, `$AUDIO_LEDGER`).
Skills: `audio-hear`, `audio-edit`, `audio-speak`, `audio-deliver`.

## No-playback verification (iron rule)
Never "listen to verify" — verify with `audio/bin/verify_audio.sh` (decode +
duration + non-silence RMS) after EVERY generation, plus transcript diffs,
ebur128/astats numbers, or spectrogram PNGs Read as images. Silent-failure WAVs
are the #1 audio bug class.

## Escalation ladders
- **ASR:** faster-whisper local (base/int8/VAD, ~4-8x RT) → whisper-cli/ggml
  (zero-python) → Groq free 8h/day (keyed) → Deepgram/AssemblyAI credits.
- **TTS:** Piper (default voice `en_US-ljspeech-high` — public-domain LJSpeech
  data, commercial-clean, ~5x RT; lessac = drafts only, Blizzard license; a
  voice card's 'license' field describes the DATASET — check lineage too) /
  Kokoro (Apache-2.0, quality) → edge-tts (unofficial, drafts) → Gemini flash
  TTS free (keyed) → ElevenLabs/OpenAI.
- **Music:** mido+fluidsynth (commercial-safe) → MusicGen-small local
  (CC-BY-NC, ~4x slower than RT) → CC assets (Freesound keyed) → paid rails.
- **Audio→MIDI (two rungs):** basic-pitch sidecar (POLYPHONIC, py3.11 uv venv
  `audio/.venv-basicpitch`, default) → librosa pyin (monophonic, no extra venv).
  Both via `audio/bin/audio2midi.py --engine basicpitch|pyin`.
- Cloning: Chatterbox (`.venv-chatterbox`, MIT, watermarked, warm ~1x RT).

## Machine truths (audio — all proven)
- **Torch on macOS arm64 = plain PyPI** (CPU+MPS wheels). The Linux
  "--index-url cpu" rule does NOT apply here — that index has no mac wheels.
- Four venvs, never cross-import: `.venv-audio` (light + faster-whisper),
  `.venv-torch` (demucs/pyannote/panns/musicgen, transformers ≥5.14, diffusers
  0.39 — 0.29 is import-broken vs transformers 5.14; musicgen+demucs re-verified
  after the upgrade), `.venv-chatterbox` (uv py3.13; pins transformers 5.2.0
  which BREAKS musicgen; needs setuptools<81 or the Perth watermarker
  import-nulls), `.venv-basicpitch` (uv py3.11 — tf-macos only required >3.11).
  An fp16-variant-only HF cache fails hub's offline snapshot guard when loaded
  by repo id — load from the snapshot DIR path instead (edit-image.sh does).
- python.org 3.14 has no CA wiring: export `SSL_CERT_FILE` from certifi before
  any python https download. panns shells to wget (absent) — assets pre-cached
  in `~/panns_data`, never re-trigger its downloader.
- pyannote: use `pyannote-community/speaker-diarization-community-1` with
  `HF_HUB_OFFLINE=1` (official repos are gated; mirror is cached locally).
- loudnorm: TWO-PASS always; `linear=true` silently falls back to dynamic when
  input_tp+gain > TP target — check `normalization_type`. Targets: -16 podcast,
  -14 streaming, -23 EBU. Loudnorm is the LAST step before encode.
- Ducking: `apad` BOTH voice branches + `amix=duration=first:normalize=0` or
  the output truncates; sidechaincompress threshold is LINEAR amplitude.
- Denoise ranking on this box: noisereduce ≈ arnndn >> afftdn (nf must sit at
  the MEASURED floor) > sox noisered (destructive). Default RNNoise weights are
  now `bd.rnnn` (beguiling-drafter — won the 2026-07-27 3-model A/B; with it
  the light-noise fricative damage is gone: 14/14 words at 10dB SNR). sh.rnnn
  can be NET-HARMFUL on heavy noise (lost a word vs the corrupt baseline) —
  noisereduce remains the strong rescue rung.
- ffmpeg here: NO rubberband filter (CLI only: `--pitch` SEMITONES), NO libass
  (captions burn via magick-overlay), `aac_at` clamps bitrate on mono, AAC pads
  duration (never assert exact durations across AAC), astats mono output has no
  "Overall" section, anoisesrc `a=` is PEAK (RMS = a/√3).
- fluidsynth pads renders past MIDI length — trim `-t bars*4*60/bpm`.
- whisper+VAD returns 0 segments on tones/music — that is anti-hallucination
  working, not a failure. fpcalc needs ≥3-4s of audio.
- ID3 chapters: ffmpeg CANNOT write them (silent drop) — mutagen CHAP + CTOC
  with TOP_LEVEL|ORDERED. m4b needs explicit `-f mp4`. python-pptx audio =
  `add_movie(mime_type='audio/mpeg', poster_frame_image=...)`.
- sox: always `-b 16` (canon; the 32-bit→lame failure is stale on LAME 4.0 —
  tested — but 16-bit stays canon for size/portability).

## Licensing ledger (doctrine)
Every generated asset appends a row to `$AUDIO_LEDGER` (date, file, tool,
model/voice, license, commercial_ok). Non-commercial lanes: MusicGen (CC-BY-NC),
XTTS-v2 (CPML), ElevenLabs free (attribution+NC), BBC SFX (RemArc), edge-tts
(gray). Commercial-safe: mido/fluidsynth compositions, sox synth SFX, Kokoro
(Apache-2.0), Chatterbox (MIT, watermarked). Pre-ship check:
`awk -F'\t' '$6=="no"' $AUDIO_LEDGER`. Full table: `audio/LICENSES.md`.
