---
name: sensory-edit
description: Edit images and video locally at $0 — crop/resize/compress, background removal, vectorization, GIF, subtitles, loudness, EXIF hygiene, quality checks. Use for any image/video transformation task.
---

# sensory-edit — local editing organs (always free)

Source the environment first: `. "$HOME/sensory-engine/bin/env.sh"` (sets `$IM`,
venv PATH, `$SENSORY_FONT`, `$SOFFICE`). Then pick the verified recipe in
`~/sensory-engine/recipes/`:

| Task | Recipe / tool |
|---|---|
| 16:9 → 9:16 social crop | `video-social-crop.md` (always `-pix_fmt yuv420p -movflags +faststart`) |
| Video → GIF | `video-palette-gif.md` (palettegen/paletteuse split, NEVER naive; gifsicle crush) |
| Subtitles (transcribe+burn) | `video-subtitles.md` (faster-whisper → SRT; burn via magick overlay — **this ffmpeg has NO drawtext/libass**) |
| Audio loudness for social | `video-loudnorm.md` (I=-14 two-pass linear) |
| Did my edit degrade quality? | `video-quality-check.md` (ffmpeg SSIM/VMAF; magick compare prints DISTORTION not similarity) |
| Thumbnails / big images | `image-thumbnail-vips.md` (vips streams — 50MP+ NEVER through ImageMagick) |
| PNG/JPEG crush | `image-png-crush.md`, `image-jpeg-mozjpeg.md` (mozcjpeg eats only PPM: pipe `magick in ppm:-`) |
| Background removal → vector | `bin/cutout-vector.sh in.png outdir/` (rembg → potrace + vtracer) |
| Color vector (vtracer) | ONLY via `bin/vtracer-convert` (3.13 sidecar — the pip wheel SEGFAULTS on Python 3.14) |
| EXIF/GPS strip | `image-exif-forensics.md` — **auto-orient BEFORE `exiftool -all=`**, re-embed ICC for print |
| Brand palette extraction | `image-brand-palette.md` (`-depth 8` first; histogram sort for dominance) |
| HEIC phone photos | `image-heic.md` (heif-convert FIRST, before anything else) |

Escalation ladder: local CLI → free API lane → paid rail (only if key present AND
free lane can't do it). Log which rung you used. AI-instructed edits (inpainting,
"make it blue") need a rail key — see `~/sensory-engine/RAILS.md`.
