# image-thumbnail-vips

## Purpose
Fast, low-memory thumbnails. libvips streams tiles instead of decoding the whole image, so route anything big (50MP+) through vipsthumbnail, never ImageMagick. Verified 3x faster than magick on the 4000px master.

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh
# resize to 960px wide, keep aspect, strip metadata
vipsthumbnail in.png --size 960x -o '/abs/or/rel/thumb.png[strip]'
# then crush (see recipes/image-png-crush.md):
pngquant --quality 60-85 --force --output thumb-q.png thumb.png
oxipng -o 4 --strip safe -q thumb-q.png
```

## Verified timing (fixture-master-4000.png, 4000x2667)
- `vipsthumbnail --size 960x -o 'thumb.png[strip]'` → real 0.48s, 866,292 B, 8-bit PNG
- `magick fixture-master-4000.png -resize 960x -strip thumb.png` → real 1.52s, 3,127,387 B, **16-bit** PNG

## Assertions
- Output exists and `magick identify` reports expected width (960) and 8-bit depth.
- vips wall time < magick wall time on the same source.

## Gotchas
- QUOTE the output suffix: `-o 'thumb.png[strip]'` — unquoted `[strip]` is a zsh glob → "no matches found".
- `-o` output path is interpreted relative to the INPUT file's directory unless you give an absolute path.
- magick preserves 16-bit depth from 16-bit sources, tripling PNG size; vipsthumbnail writes 8-bit — usually what you want for web thumbs. Force magick with `-depth 8` if you must use it.
- `--size 960x` = width-constrained; `--size x960` height; `--size 960x960` fit-inside. Default never enlarges (add `--size 960x<` semantics via vipsthumbnail options if needed).
