# previz spec schema (v1)

One JSON file = one blockout shot. Deliberately small: this is a **control
signal** for AI-video rails, not a scene format. Built by `builder.py` under
`blender -b`, rendered to PNG frames + mp4 via `bin/previz-render`.

```
{
  "objects":  [ Object, ... ],
  "camera":   Camera,
  "lights":   { "preset": "three_point" | "single_key" | "sun" },
  "render":   Render
}
```

## Object

```
{
  "kind":  "box|sphere|cylinder|cone|wedge|ground|cyclorama|mannequin|car_block|tree_cone",
  "id":    "unique_name",            // required, becomes the Blender object name
  "color": "red",                    // palette id (below) OR [r,g,b] floats 0-1; default "clay"
  "pos":   [x, y, z],                // meters; default [0,0,0]
  "rot":   [rx, ry, rz],             // DEGREES, XYZ euler; default [0,0,0]
  "scale": [sx, sy, sz],             // default [1,1,1]
  "pose":  "stand|walk|reach",       // mannequin only; default "stand"
  "keyframes": [                     // optional, animates the object root
    { "frame": 1,  "pos": [..], "rot": [..], "scale": [..] },
    { "frame": 48, "pos": [..] }     // any subset of pos/rot/scale per key
  ]
}
```

Unit conventions (all primitives are ~1 unit before `scale`, sit on z=0 when
`pos` z=0 except box/sphere which are centered — lift them by half height):

| kind       | footprint (scale=1)                                          |
|------------|--------------------------------------------------------------|
| box        | 1x1x1 cube, **centered** — set pos z = sz/2 to rest on floor |
| sphere     | diameter 1, centered, smooth-shaded                          |
| cylinder   | d=1, h=1, centered                                           |
| cone       | base d=1, h=1, centered                                      |
| wedge      | 1x1x1 ramp, slope rising toward +Y, base at z=-0.5 (centered)|
| ground     | 1x1 plane at z=0 — scale it big, e.g. [40,40,1]              |
| cyclorama  | 20w x 10d x 6h studio cyc: floor at z=0, curved wall in +Y — shoot toward +Y |
| mannequin  | 1.9-unit 9-part blocky biped (head, torso, hips, 2 arms, 2 legs, 2 feet), faces -Y, feet at z=0 |
| car_block  | 2.2 x 1.0 box body + 4 cylinder wheels (dark), faces +X, wheels on z=0 |
| tree_cone  | dark trunk + 1.3-unit colored cone, base at z=0              |

## Colors (Workbench renders these FLAT — prompts address objects by them)

8 flat IDs: `red orange yellow green cyan blue purple magenta`
plus `clay` (neutral gray, the default) and `emissive` (white, glows in eevee).
Or any `[r,g,b]` array (0-1 floats).

## Camera

```
{
  "rig":    "static | dolly | orbit | push_in",   // dolly and push_in are synonyms
  "focal":  35,                       // mm (18/35/50/85 recommended)
  "from":   [x, y, z],                // start position (static: THE position)
  "to":     [x, y, z],                // dolly/push_in end position
  "target": [x, y, z],                // aim point (Track-To), default [0,0,1]
  "keyframes": [                      // optional override: explicit pos keys
    { "frame": 1, "pos": [..] }, ...  // still aims at target
  ]
}
```

- `static`: camera fixed at `from`, aimed at `target`.
- `dolly` / `push_in`: linear travel `from` → `to` over the full frame range.
- `orbit`: camera at `from` orbits 360° around `target` over the clip
  (loop-friendly: frame N+1 would equal frame 1).
- All interpolation is LINEAR (constant speed — this is a motion control
  signal; ease curves would leak into the AI-video motion transfer).

## Render

```
{
  "engine": "workbench" | "eevee",   // workbench = flat clay, fastest, the default look
  "res":    [704, 704],              // Seedance ref window: 640x640–834x1112 (704x704 / 832x1112 family)
  "fps":    24,
  "frames": 120,                     // frame 1..frames inclusive (frames/fps = seconds)
  "out":    "blockout"               // basename: <outdir>/blockout.mp4 + blockout-f0.png + frames/
}
```

Workbench setup applied by the builder: `color_type='MATERIAL'` (flat per-object
color), studio light, shadows + object outlines on, solid gray world background,
8-sample AA. View transform is forced to `Standard` (default AgX desaturates the
flat ID colors — red renders pink). Scene lights are ignored by Workbench;
for eevee they are auto-scaled to 35% so Standard doesn't blow out.
Output: PNG frames → brew ffmpeg CLI (`libx264 -pix_fmt yuv420p
-movflags +faststart`, correct `-framerate`) — never Blender's muxer.

## Invocation

```
previz/bin/previz-render <spec.json> <outdir>
# artifacts: <outdir>/<out>.mp4, <outdir>/<out>-f0.png, <outdir>/frames/f####.png
```
