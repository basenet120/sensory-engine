# video-quality-check — SSIM / VMAF objective quality scoring

## Purpose
Score a recompressed/processed clip against its source. Catch "the export
looks mushy" numerically before anyone's eyes have to.

## Verified: ffmpeg SSIM (whole clip)
```bash
source "$HOME/sensory-engine/bin/env.sh"
ffmpeg -hide_banner -t 8 -i original.mp4 -i recompressed.mp4 \
  -lavfi ssim -f null - 2>&1 | grep Parsed_ssim
```
Demo scores on fixture-30s.mp4 (first 8s) vs libx264 re-encodes:
- crf 35: `All:0.978131 (16.60 dB)` — visibly degraded tier
- crf 18: `All:0.997808 (26.59 dB)` — visually transparent tier
Rule of thumb: All ≥ 0.99 good, 0.97–0.99 acceptable for social, < 0.95 bad.

## Verified: VMAF (available on this Mac!)
`ffmpeg -filters | grep vmaf` → `libvmaf` IS built in (enable-libvmaf), with
the built-in default model — no model file download needed:
```bash
# order: distorted first, reference second
ffmpeg -hide_banner -i recompressed.mp4 -t 8 -i original.mp4 \
  -lavfi "[0:v][1:v]libvmaf" -f null - 2>&1 | grep 'VMAF score'
```
Verified: crf35 clip scored `VMAF score: 79.445486` (≈80 = "annoying but
watchable"; aim ≥ 90 for delivery). VMAF runs ~0.68x realtime at 1080p here —
use `-t` windows on long content. SSIM remains the cheap first pass.

## Verified: magick compare on single frames
```bash
ffmpeg -y -v error -ss 4 -i original.mp4     -frames:v 1 ref.png
ffmpeg -y -v error -ss 4 -i recompressed.mp4 -frames:v 1 enc.png
magick compare -metric SSIM ref.png enc.png null: 2>&1
```
**GOTCHA — output convention on this IM build (7.1.2):** it prints a
DISTORTION, not similarity: identical images → `0 (0)`; our crf35 frame →
`910.712 (0.0138966)`. Similarity ≈ 1 − parenthesized value → 0.986 (agrees
with ffmpeg's 0.978 clip average). Also: compare writes the metric to STDERR
and exits non-zero when images differ — capture `2>&1` and don't `set -e`
around it.

## Gotchas
- ffmpeg ssim/libvmaf compare frame-by-frame IN ORDER — inputs must be
  frame-aligned (same fps, same start). Trim both identically (`-t`, `-ss`
  before `-i`) or scores are garbage.
- Resolution must match; scale one input first if needed
  (`[0:v]scale=1920:1080[d];[d][1:v]libvmaf`).
- For libvmaf the DISTORTED stream is input 0, REFERENCE is input 1 —
  swapping them skews scores.
- `-ss 4` before `-i` seeks to nearest keyframe-decoded frame; both extracts
  use the same seek so frames correspond.
