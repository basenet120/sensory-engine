# image-png-crush

## Purpose
Two-stage lossy+lossless PNG compression: pngquant (palette quantization, lossy) then oxipng (lossless recompress + safe metadata strip). Verified 93% total reduction on a real photo-like PNG.

## Verified commands
```bash
source $HOME/sensory-engine/bin/env.sh
S0=$(stat -f%z in.png)
pngquant --quality 60-85 --force --output q.png in.png
S1=$(stat -f%z q.png)
cp q.png final.png
oxipng -o 4 --strip safe -q final.png          # optimizes in place
S2=$(stat -f%z final.png)
python3 -c "a,b,c=$S0,$S1,$S2; assert b<a and c<b, 'not shrinking'; print(f'total {100*(a-c)/a:.1f}% saved')"
```

## Verified result (960x640 8-bit gradient thumb from fixture-master-4000.png)
- original 866,292 B → pngquant 67,626 B (92.2% saved) → oxipng 59,533 B (further 12.0%)
- **Total 93.1% saved.** Visual check (Read pixels): text crisp, only mild dithering in gradient.

## Assertions
- Bytes strictly shrink at each step (assert b<a and c<b).
- Output still decodes: `magick identify final.png` succeeds, dims unchanged.

## Gotchas
- pngquant exits nonzero (99) if it can't hit the quality floor — then it writes NO output; handle by falling back to oxipng-only on the original.
- `--force` needed to overwrite an existing output file.
- oxipng modifies the file in place when given one path; keep a copy if you need the intermediate for byte assertions.
- `--strip safe` keeps color-critical chunks; do NOT use `--strip all` on images destined for print/color-managed workflows.
- Result is palette (indexed) PNG — fine for web, but don't feed it back into further editing pipelines; keep the pre-quant master.
