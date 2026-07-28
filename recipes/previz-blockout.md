# previz-blockout — Blender clay blockouts as AI-video control signals

## Purpose
Author a low-poly textureless scene as a small JSON spec, render it headless in
Blender (5.2.0 LTS, brew cask) to clay frames + mp4, then feed that blockout to
the generation rails that provably follow it. Composition and camera language
are decided for ~$0 in seconds; the paid rail only runs once, on a proven shot.

## Invocation (verified 2026-07-28)
```bash
"$HOME/sensory-engine/previz/bin/previz-render" <spec.json> <outdir>
# artifacts: <outdir>/<out>.mp4  <outdir>/<out>-f0.png  <outdir>/frames/f####.png
```
Spec format: `previz/spec-schema.md` (objects / camera / lights / render — that
file is the schema of record; don't restate it from memory). Sample specs live
in `previz/specs/` (`test-orbit.json`, `experiment-dolly.json`).

Verified run: `test-orbit.json` body at 320x320 / 12 frames rendered in
**1.3s wall** — PREVIZ_OK, 12 PNGs, 0.5s yuv420p mp4, frame-0 Read as pixels
(red car block, green cone tree, gray ground — colors literal, not AgX-washed).

Exit codes: 2 bad args/spec path, 3 blender binary missing
(`brew install --cask blender`), 1 render/assembly failure. Binary search
order: `PATH` → `/opt/homebrew/bin/blender` →
`/Applications/Blender.app/Contents/MacOS/Blender`.

## The Clay Box (what exists in builder.py v1)
| group | kinds |
|---|---|
| geometry | `box` `sphere` `cylinder` `cone` `wedge` |
| environment | `ground` (1x1 plane — scale it, e.g. [40,40,1]) · `cyclorama` (20x10x6 studio cyc, shoot toward +Y) |
| figures | `mannequin` (9-part biped, 1.9u, poses `stand`/`walk`/`reach`, faces -Y) |
| vehicles | `car_block` (2.2x1.0 + 4 dark wheels, faces +X) |
| nature | `tree_cone` (dark trunk + colored cone) |

Colors: 8 flat IDs (`red orange yellow green cyan blue purple magenta`) +
`clay` (default) + `emissive` (glows in eevee only) + any `[r,g,b]` floats.
Prompts address objects by color: "the red block is a vintage car".
Camera rigs: `static` / `dolly`(=`push_in`) / `orbit` (seamless loop) /
explicit `keyframes`. All interpolation LINEAR by design — ease curves would
leak into motion transfer. Lights: `three_point` / `single_key` / `sun`
(Workbench ignores them; eevee sees them at 35% energy).

## Render-size doctrine
Final renders honor **Seedance's ref window: 640x640–834x1112**. Use the
**704x704** (square) or **832x1112** (portrait) family. Ref clips: 2–15s
combined across all `video_urls`. Off-window refs get rejected or resized
server-side — never hand the rail a size decision.

## Iterate cheap, then commit (doctrine)
1. **Proof loop:** `workbench`, `res: [320, 320]`, 12–24 frames. ~1–2s per
   iteration — Read frame-0 + a couple of frames, adjust the spec, repeat.
   Never debug composition at final res.
2. **Final blockout:** same spec, `res: [704, 704]`, full frame count,
   still workbench (flat clay IS the control look; eevee only when emissive
   or real shadows matter).
3. **One paid generation per deliverable** — the blockout must be right first.

## The two control lanes (plan-verified facts)
| lane | control | how | cost |
|---|---|---|---|
| **Wan VACE 14B `/depth`** (fal) | GEOMETRY-EXACT | `video_url` = our RGB blockout mp4, `preprocess=true` derives depth server-side; `ref_image_urls` carry style | ~$0.08/s, 720p/16fps, no audio |
| **Seedance 2.0 ref-to-video** | HIGH motion/camera (statistical) | `video_urls=[blockout]` transfers motion + camera language, NOT style; pair with a styled `@Image1` keyframe | ~$0.15–0.2/s, best quality + native audio |

- VACE = the control rung (geometry lock), Seedance = the beauty rung.
- Styled keyframe bridge: NB Pro still-restyle on `<out>-f0.png` ("render this
  exact scene photoreal, keep camera + placement", ~$0.13); check composition
  drift with a `magick compare` overlay before spending on video.
- Seedance i2v start+end (styled stills from blockout frames A/B) locks
  endpoint compositions; mid-shot motion is prompt-only.
- Adherence judging: overlay rail output on the blockout (`magick compare` +
  Read the diff) — never eyeball-claim adherence.

## Gotchas (machine-verified)
- Engine id is **`BLENDER_EEVEE`** (5.0 renamed it back from `_NEXT`); the
  static enum hides Workbench/Cycles — builder probes by assignment.
- Default **AgX view transform desaturates flat IDs** (red renders pink) —
  builder forces `Standard`. Keep it that way: this is a control signal.
- Workbench flat color = `shading.color_type='MATERIAL'` reading
  `material.diffuse_color`, not the node tree.
- mp4 assembly is brew ffmpeg CLI (`libx264 -pix_fmt yuv420p -movflags
  +faststart`), never Blender's muxer.
- Blender exits 0 after an unhandled `--python` exception — builder hard-exits
  1 itself, and previz-render re-verifies artifacts (its grep pipeline eats
  the exit code).
- `box`/`sphere`/`cylinder`/`cone` are **centered** — lift by half height to
  rest on the floor (`pos` z = sz/2). `mannequin`/`car_block`/`tree_cone`/
  `wedge` bases already sit at z=0 (wedge at z=-0.5, centered like box).
- Orbit rig keys frame_end+1 so frame 1 == frame N+1: loop-friendly.

## Acceptance
`gauntlet.d/T11-previz.sh <outdir>` — inline 2-object dolly spec, 12 frames
320x320 workbench; asserts frame count, non-black frames, yuv420p, duration.
SKIPs (77) on machines without Blender.
