# image-jpeg-mozjpeg

## Purpose
Smallest-possible JPEGs at equal visual quality using mozjpeg's trellis quantization. Verified 36% smaller than magick-written JPEG at the same quality setting with equal PSNR.

## Verified command
```bash
source $HOME/sensory-engine/bin/env.sh
# mozcjpeg only accepts PPM/BMP input — pipe through magick
magick in.png ppm:- | mozcjpeg -quality 78 > out.jpg
```

## Verified comparison (960x640 gradient+text thumb)
- mozjpeg q78: **9,412 B**, PSNR vs source 43.31 dB
- `magick in.png -quality 78 im.jpg`: 14,708 B, PSNR 43.24 dB
- → mozjpeg **36.0% smaller at slightly BETTER PSNR**. Visual check (Read pixels): clean, no visible artifacts.

## Assertions
- mozjpeg bytes < magick bytes at same -quality.
- PSNR (magick compare -metric PSNR src out null:) within ~0.5 dB of the magick JPEG, ideally >40 dB for photographic content.

## Gotchas
- `mozcjpeg` is the engine symlink at $HOME/sensory-engine/bin/mozcjpeg (on PATH after sourcing env.sh). It CANNOT read PNG — always pipe `magick in.png ppm:-`.
- PPM is RGB-only: alpha is dropped. Flatten deliberately first if transparency matters: `magick in.png -background white -flatten ppm:-`.
- The PPM pipe strips all metadata/ICC implicitly — mozjpeg output has no EXIF and no color profile. Re-embed sRGB if color-managed delivery is needed (see image-exif-forensics.md).
- `magick compare -metric SSIM` on this build prints an RMSE-style pair, not SSIM in [0,1] — use `-metric PSNR` for quality checks.
- Useful extra flags: `-progressive` is mozcjpeg's default (good); `-quality 70-80` is the sweet spot for web photos.
