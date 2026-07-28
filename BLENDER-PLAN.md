# BLENDER PREVIZ LAYER — plan (research-verified 2026-07-28)

Goal: low-poly textureless **blockout scenes** in Blender become the engine's
composition/motion control signal for AI video. Author a scene (script, GUI, or
Claude), render clay clips + stills, feed them to the generation rails that
provably follow them. "Extreme control" = geometry-locked when needed.

## Verified ground truth
- **Blender 5.2.0 LTS** current, `brew install --cask blender` (ships `blender`
  CLI wrapper; bundled Python 3.13). NOT installed yet. Pin the LTS.
- Headless: `blender -b --python build.py -- spec.json out/` is canonical.
  Workbench (flat clay, fastest) + EEVEE work in background *on a machine with
  a display* (this Mac ✓); Cycles-Metal is the fully-headless fallback.
  Gotcha: 5.0 renamed the engine id back to `BLENDER_EEVEE`.
- **blender-mcp** (ahujasid, 25k★, de-facto standard, no official alternative):
  addon in Blender + `uvx blender-mcp`, JSON/TCP on localhost:9876; needs the
  GUI running — which is the point: the viewport IS the user's editor. Tools:
  execute_blender_code (workhorse), get_viewport_screenshot (verify loop),
  scene/object CRUD. Pin a commit; skip its keyed asset integrations.

## The conditioning matrix (all schema/doc-verified, ranked by control)
| Rank | Lane | Control | Key | Cost | Notes |
|---|---|---|---|---|---|
| 1 | **Wan VACE 14B `/depth`** (fal) | GEOMETRY-EXACT — `video_url` = our RGB blockout, `preprocess=true` derives depth server-side; `ref_image_urls` carry style | owned | ~$0.08/s | 720p/16fps, no audio, older base — the control rung, not the beauty rung |
| 2 | **Seedance 2.0 ref-to-video** | HIGH motion/camera (statistical) — `video_urls` transfer motion + camera language, NOT style; pair with styled `@Image1` | owned | ~$0.15-0.2/s | best quality + free native audio; refs must be 640x640–834x1112, 2–15s combined |
| 3 | Seedance 2.0 i2v start+end | locked endpoint compositions (styled stills from blockout frames A/B) | owned | same | mid-shot motion is prompt-only |
| 4 | Veo 3.1 | styled-still first/last frame + 3 ingredient images; **cannot ingest clips** | owned | $0.10-0.40/s | below Seedance for this layer |
| 5 | Runway Aleph 2 | strongest single-call v2v restyle + up to 5 styled keyframes | **not owned** | $0.28/s | the buy-trigger for this layer if 1+2 fall short |
| bridge | NB Pro still-restyle | blockout still → styled keyframe ("render this exact scene photoreal, keep camera + placement") | owned | ~$0.13 | probe composition drift via magick compare overlay |

## Architecture: one JSON scene spec, three frontends
`previz/spec` schema (deliberately small — a control signal, not a scene
format): `objects[{kind, id, color, pos, rot, scale, pose?, keyframes?}]`,
`camera{rig, focal, keyframes}`, `lights{preset}`, `render{engine, res, fps,
range, passes[clay|depth|lineart]}`.
- **Rung C (day one):** Claude authors specs → headless bpy builds + renders →
  low-res Workbench proofs Read in seconds → user gives verbal notes → final
  render feeds the rails. Zero new UI.
- **Rung A (phase 2):** blender-mcp — user drags objects/camera in the real
  viewport; `scene_to_spec`/`spec_to_scene` helpers round-trip to the same
  JSON; Claude renders/verifies over the socket. ~1h install. (User needs only
  G/R/S + orbit — a 15-minute Blender vocabulary.)
- **Rung B (phase 3, only on demonstrated friction):** minimal react-three-fiber
  + drei gizmo page emitting the same spec; Playwright-verifiable. No
  theatre.js (maintenance risk). glTF export = static-geometry escape hatch
  only; camera moves always travel via the spec.

## The Clay Box (primitive kit, pure bpy — no external assets in v1)
Figures: 9-part posable mannequin (stand/walk/run/sit/reach), crowd capsules,
quadruped blob. Geometry: box, sphere, cylinder, cone, wedge, torus, arch.
Vehicles: car-block, truck-block, flyer. Architecture: tower, gable-house,
doorway, stairs, column, bridge. Nature: cone-tree, lollipop-tree, ico-rock,
dome-hill, water-plane. Props: table, chair, screen-slab, orb. Environment:
ground, cyclorama, sky dome. Lights: three-point, single-key, sun+sky,
emissive. Cameras: static, dolly, orbit, crane, push-in, handheld-noise;
focals 18/35/50/85. Materials: clay gray + 8 flat ID colors (prompts address
objects: "the red block is a vintage car") + emissive white.
Render sizes honor Seedance's ref window (704x704 / 832x1112 family).

## Phases
1. **Foundation ($0, ~half day):** setup.d module (brew cask blender, pinned;
   engine smoke render x3 engines into bin/smoke.sh as conditional check);
   `previz/` spec schema + bpy builder + Clay Box; recipes/previz-blockout.md;
   gauntlet T-previz (spec→1s clip headless, frame-count + non-black assert).
2. **THE EXPERIMENT (~$1, the go/no-go):** one 5s dolly blockout (two cubes +
   sphere + mannequin), rendered as 704x704 clip + frame-0 still. A/B the two
   owned control lanes: (a) Seedance ref-to-video with @Video1=blockout +
   @Image1=NB-Pro-styled keyframe; (b) Wan VACE /depth with style refs.
   Judge adherence by overlaying outputs on the blockout (magick compare +
   Read). Winner becomes the recipe default; matrix updated with measured
   numbers.
3. **Interactive (Rung A):** blender-mcp install + spec round-trip helpers +
   recipe: "user blocks the scene in viewport → engine renders → rails".
4. **Scale:** multi-shot previz (VSE/ffmpeg concat within Seedance's 15s
   combined-ref limit), pose library for the mannequin, Aleph 2 buy decision,
   Seedance 2.5 upgrade path (30s shots, ~50 refs — BytePlus first).
5. **Web GUI (Rung B):** only if Blender friction is real.

## Costs
Layer itself: $0 (Blender GPL, all local). Experiment: ~$1. Production use:
whatever the chosen rail costs — VACE ~$0.08/s, Seedance ~$0.15-0.2/s.
