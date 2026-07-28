# video-palette-gif — high-quality small GIF from video

## Purpose
Video clip → GIF that doesn't look like 1998. NEVER do naive
`ffmpeg -i in.mp4 out.gif` (generic 256-color palette + bad dither = ugly AND
huge). Always palettegen/paletteuse, then crush with gifsicle.

## Verified commands
```bash
source "$HOME/sensory-engine/bin/env.sh"
# 1) palette-optimized GIF at 480px wide, 12fps, first 6s
ffmpeg -y -v error -ss 0 -t 6 -i in.mp4 \
  -vf "fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
  out.gif

# 2) crush
gifsicle -O3 --lossy=80 out.gif -o out-crushed.gif
```
Verified on `$ASSETS_TEST/fixture-30s.mp4` (6s @480px):
871,567 B raw → 821,339 B crushed, 72 frames, 480x270.

## Assertions
```bash
# animated: frame count > 1
gifsicle --info out-crushed.gif | head -1   # "... 72 images"
# size budget < 2MB
python3 -c "import os,sys; s=os.path.getsize('out-crushed.gif'); print(s); sys.exit(s>=2_000_000)"
```

## Gotchas
- The whole filtergraph (with the `;`) must be ONE `-vf`/`-filter_complex`
  string; the `split` is what lets palettegen see the same frames paletteuse
  consumes in a single pass.
- `stats_mode=diff` favors moving areas — better for screen recordings and
  motion; drop it for static-ish content.
- Size levers, in order of impact: duration (`-t`), width (`scale=360:-1`),
  fps (`fps=8-15`), `--lossy=80..160`, `bayer_scale` (higher = coarser dither,
  smaller file).
- `--lossy` needs gifsicle >=1.92 (we have 1.96).
- This build's gifsicle prints frame count on the FIRST info line
  (`N images`); parse that, not per-frame lines.
