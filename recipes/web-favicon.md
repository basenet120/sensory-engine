# web-favicon — favicon set generation

## Which lane works
**Primary: `bin/realfavicon-fixed` (realfavicon 0.8.4 with svgdom pinned to 0.1.19).**
The sharp/magick lane below stays as the verified fallback.

Root cause (corrected 2026-07-27): the "Invalid State Error" crash from
`svgdom/src/utils/tagUtils.js:66 ensureXMLSerializableName` is NOT a Node 26 bug —
it reproduces on Node 22 too. It's svgdom's newer spec-strict serializer
(0.1.2x rejects names the older serializer accepted). realfavicon declares
`svgdom ^0.1.19`, so a bare install pulls the broken 0.1.28. Fix: engine-owned
install at `node-tools/` with `"overrides": {"svgdom": "0.1.19"}`. Verified both
ways on this machine: 0.1.28 crashes, 0.1.19 completes.

Install gotcha: this machine has brew libvips, which makes sharp's npm installer
attempt a source build (fails wanting node-addon-api). Install with
`SHARP_IGNORE_GLOBAL_LIBVIPS=1` so sharp uses its prebuilt darwin-arm64 binary
(setup.d/35-node-tools.sh does this).

## Primary commands (verified 2026-07-27 on cutout.png 1024x1024)
```bash
source "$HOME/sensory-engine/bin/env.sh"
L="$HOME/sensory-engine/assets/test/out-cutout-vector-v2/cutout.png"
OUT=favicon; mkdir -p "$OUT"

cat > settings.json <<'EOF'
{
  "icon": {
    "desktop": {
      "regularIconTransformation": { "type": "none" },
      "darkIconType": "none",
      "darkIconTransformation": { "type": "none" }
    },
    "touch": { "appTitle": "SE", "transformation": { "type": "none" } },
    "webAppManifest": {
      "name": "Sensory Engine", "shortName": "SE",
      "backgroundColor": "#ffffff", "themeColor": "#FF3B30",
      "transformation": { "type": "none" }
    }
  },
  "path": "/"
}
EOF

realfavicon-fixed generate "$L" settings.json "$OUT/data.json" "$OUT/"
# data.json .markups[] holds the <link> tags to inject; or:
# realfavicon-fixed inject "$OUT/data.json" outdir/ index.html
```
Output set: `favicon.ico` (48+32+16 frames), `favicon.svg`, `favicon-96x96.png`,
`apple-touch-icon.png` (180x180), `web-app-manifest-192x192.png` + `-512x512.png`,
`site.webmanifest`. All confirmed via magick identify; 512px read visually:
red rounded square + white "SE" intact.

Settings JSON must be the new shape above (`{"icon":{desktop,touch,webAppManifest},"path"}`).
The old RFG-v1 `{"design":{...}}` shape fails with
`Cannot read properties of undefined (reading 'desktop')`.

## Fallback commands (sharp/magick, verified 2026-07-26 on fixture-logo.png 800x800)
```bash
source "$HOME/sensory-engine/bin/env.sh"
L="$ASSETS_TEST/fixture-logo.png"; OUT=favicon; mkdir -p "$OUT"

for S in 16 32 180 192 512; do
  N=favicon-${S}x${S}.png
  [ $S = 180 ] && N=apple-touch-icon.png
  [ $S = 192 ] && N=android-chrome-192x192.png
  [ $S = 512 ] && N=android-chrome-512x512.png
  sharp -i "$L" -o "$OUT/$N" resize $S $S >/dev/null
  pngquant --force --skip-if-larger --quality 70-95 --output "$OUT/$N" "$OUT/$N" || true
  oxipng -o 2 --strip safe -q "$OUT/$N"
done

# Multi-resolution .ico (16+32+48 in one file)
magick "$L" -resize 48x48 -define icon:auto-resize=16,32,48 "$OUT/favicon.ico"
```
Plus a `site.webmanifest` pointing at the two android-chrome PNGs
(`theme_color: #FF3B30`, `background_color: #ffffff`, `display: standalone`).

HTML to serve (fallback lane):
```html
<link rel="icon" href="/favicon.ico" sizes="48x48">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/favicon-16x16.png">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="manifest" href="/site.webmanifest">
```

## Gotchas
- svgdom >=0.1.2x breaks realfavicon 0.8.4 on ANY Node ("Invalid State Error",
  spec-strict serializer) — the old "Node 26" diagnosis was wrong. Always go
  through `realfavicon-fixed` (node-tools pin), never the global `realfavicon`.
- Installing node-tools without `SHARP_IGNORE_GLOBAL_LIBVIPS=1` fails: brew
  libvips triggers sharp's source-build path.
- `magick -define icon:auto-resize=16,32,48` must come AFTER the input; resize the source
  to the largest frame (48) first so the ico stays small (~15KB).
- pngquant may exit non-zero with --skip-if-larger on tiny images; `|| true` then oxipng.
- Apple touch icons should not have transparency for older iOS. realfavicon
  flattens the touch icon onto white itself; for the fallback lane add
  `-background '#fff' -flatten` (magick) or sharp `flatten` for the 180px icon.
