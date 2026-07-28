#!/bin/bash
# T09-ai-edit-loop — instructed AI image editing (see -> edit -> see) at $0.
# The PASS path is fully local and keyless: timbrooks/instruct-pix2pix on MPS
# via bin/edit-image.sh (pre-cached by setup.d/57-edit-lane.sh; warm load ~1-2s,
# 15 steps @512px ~10-15s on this machine). Keyed rails (GEMINI_API_KEY /
# OPENAI_API_KEY) are a BONUS quality section: probed only when a key exists,
# reported, never required for PASS.
# usage: bash T09-ai-edit-loop.sh <outdir>
set -u -o pipefail
. "$HOME/sensory-engine/bin/env.sh"
# python.org 3.14 has no CA wiring — raw urllib https in the bonus-rail branches
# fails with CERTIFICATE_VERIFY_FAILED without this (engine machine truth).
SSL_CERT_FILE="$("$HOME/sensory-engine/.venv/bin/python" -c 'import certifi; print(certifi.where())' 2>/dev/null)" && export SSL_CERT_FILE

OUT="${1:?usage: T09-ai-edit-loop.sh <outdir>}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"   # resolve /tmp symlink for downstream tools
fail() { echo "FAIL: $*" >&2; exit 1; }

# channel means helper: prints "R G B" as 0..1 floats
means() { magick "$1" -colorspace sRGB -format '%[fx:mean.r] %[fx:mean.g] %[fx:mean.b]' info:; }
red_dominant() { read -r r _ b <<< "$(means "$1")" && awk -v r="$r" -v b="$b" 'BEGIN{exit !(r>b)}'; }

# ------------------------------------------------ source image (must be red-dominant)
SRC="$ASSETS_GEN/pollinations-smoke.jpg"
if [ -f "$SRC" ] && red_dominant "$SRC"; then
  cp "$SRC" "$OUT/before.jpg"
  echo "[T09] source: $SRC (reused fixture)"
elif "$HOME/sensory-engine/bin/gen-image.sh" "a bright red cube on a white table, studio photo" \
       "$OUT/before.jpg" 2>/dev/null && red_dominant "$OUT/before.jpg"; then
  echo "[T09] source: gen-image.sh (network)"
else
  # self-contained fallback: deterministic red-dominant stand-in, no network
  magick -size 512x512 radial-gradient:orangered-maroon "$OUT/before.jpg" \
    || fail "could not build local stand-in source image"
  echo "[T09] source: local magick stand-in"
fi

# ------------------------------------------------ $0 LOCAL AI EDIT (the PASS path)
read -r BR BG BB <<< "$(means "$OUT/before.jpg")" || fail "could not measure before.jpg"
EDIT_PROMPT="make it blue"
T_START=$SECONDS
"$HOME/sensory-engine/bin/edit-image.sh" "$EDIT_PROMPT" "$OUT/before.jpg" "$OUT/after-local.png" \
  || fail "local instruct-pix2pix edit failed (is the model pre-cached? run setup.d/57-edit-lane.sh)"
T_EDIT=$(( SECONDS - T_START ))
magick identify "$OUT/after-local.png" >/dev/null || fail "edited image does not decode"
read -r AR AG AB <<< "$(means "$OUT/after-local.png")" || fail "could not measure after-local.png"

magick montage -font "$SENSORY_FONT" -label before "$OUT/before.jpg" \
  -label "after (ip2p local: $EDIT_PROMPT)" "$OUT/after-local.png" \
  -tile 2x1 -geometry +8+8 "$OUT/montage-local.png" || fail "montage failed"

"$VENV/bin/python" - "$BR" "$BB" "$AR" "$AB" <<'PY' || fail "edit-loop assertion failed (before must be red-dominant, after blue-dominant)"
import sys
br, bb, ar, ab = map(float, sys.argv[1:5])
assert br > bb, f"before not red-dominant: R={br:.3f} B={bb:.3f}"
assert ab > ar, f"after not blue-dominant: R={ar:.3f} B={ab:.3f}"
print(f"[T09] local ip2p loop ok: before R={br:.3f}>B={bb:.3f}; after B={ab:.3f}>R={ar:.3f}")
PY
echo "[T09] local edit wall time: ${T_EDIT}s (load + '$EDIT_PROMPT', 15 steps @<=512px)"

# ------------------------------------------------ BONUS: keyed quality rails (never required)
for RAIL in gemini openai; do
  case "$RAIL" in
    gemini) [ -n "${GEMINI_API_KEY:-}" ] || continue ;;
    openai) [ -n "${OPENAI_API_KEY:-}" ] || continue ;;
  esac
  echo "[T09] bonus rail $RAIL: instructed edit '$EDIT_PROMPT'"
  if [ "$RAIL" = gemini ]; then
    "$VENV/bin/python" - "$OUT/before.jpg" "$EDIT_PROMPT" "$OUT/after-gemini.png" <<'PY'
import base64, json, os, sys, urllib.request
key = os.environ["GEMINI_API_KEY"]
base = "https://generativelanguage.googleapis.com/v1beta"
req = urllib.request.Request(f"{base}/models", headers={"x-goog-api-key": key})
models = json.load(urllib.request.urlopen(req, timeout=60)).get("models", [])
cands = [m["name"].split("/")[-1] for m in models
         if "image" in m["name"].lower()
         and "generateContent" in m.get("supportedGenerationMethods", [])]
assert cands, "no image-capable generateContent model discovered"
# Prefer the editing-arena leader (pro-image, stable over preview), then newest flash.
def rank(n):
    return ("-preview" in n, "pro-image" not in n, "3.1" not in n, n)
model = sorted(cands, key=rank)[0]
print(f"[T09] gemini model (discovered): {model}")
img_b64 = base64.b64encode(open(sys.argv[1], "rb").read()).decode()
body = json.dumps({"contents": [{"parts": [
    {"inline_data": {"mime_type": "image/jpeg", "data": img_b64}},
    {"text": sys.argv[2]}]}]}).encode()
req = urllib.request.Request(f"{base}/models/{model}:generateContent", data=body,
                             headers={"x-goog-api-key": key, "Content-Type": "application/json"})
resp = json.load(urllib.request.urlopen(req, timeout=180))
for part in resp["candidates"][0]["content"]["parts"]:
    blob = part.get("inlineData") or part.get("inline_data")
    if blob:
        open(sys.argv[3], "wb").write(base64.b64decode(blob["data"]))
        sys.exit(0)
raise SystemExit("gemini response contained no image part")
PY
  else
    "$VENV/bin/python" - "$OUT/before.jpg" "$EDIT_PROMPT" "$OUT/after-openai.png" <<'PY'
import base64, json, os, sys, urllib.request, uuid
key = os.environ["OPENAI_API_KEY"]
req = urllib.request.Request("https://api.openai.com/v1/models",
                             headers={"Authorization": f"Bearer {key}"})
models = [m["id"] for m in json.load(urllib.request.urlopen(req, timeout=60))["data"]]
cands = sorted(m for m in models if m.startswith("gpt-image"))
assert cands, "no gpt-image-* model discovered"
model = cands[0]
print(f"[T09] openai model (discovered): {model}")
boundary = uuid.uuid4().hex
img = open(sys.argv[1], "rb").read()
def field(name, value):
    return (f"--{boundary}\r\nContent-Disposition: form-data; name=\"{name}\"\r\n\r\n{value}\r\n").encode()
body = field("model", model) + field("prompt", sys.argv[2]) + field("quality", "low")
body += (f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"before.jpg\"\r\n"
         "Content-Type: image/jpeg\r\n\r\n").encode() + img + b"\r\n"
body += f"--{boundary}--\r\n".encode()
req = urllib.request.Request("https://api.openai.com/v1/images/edits", data=body, headers={
    "Authorization": f"Bearer {key}",
    "Content-Type": f"multipart/form-data; boundary={boundary}"})
resp = json.load(urllib.request.urlopen(req, timeout=300))
open(sys.argv[3], "wb").write(base64.b64decode(resp["data"][0]["b64_json"]))
PY
  fi
  if [ -f "$OUT/after-$RAIL.png" ] && magick identify "$OUT/after-$RAIL.png" >/dev/null 2>&1; then
    read -r XR _ XB <<< "$(means "$OUT/after-$RAIL.png")"
    echo "[T09] bonus $RAIL edit: R=$XR B=$XB (blue-dominant: $(awk -v r="$XR" -v b="$XB" 'BEGIN{print (b>r)?"yes":"no"}'))"
  else
    echo "[T09] bonus rail $RAIL failed (non-fatal)"
  fi
done

echo "PROOF: \$0 local instruct-pix2pix edit '$EDIT_PROMPT' turned red-dominant image blue-dominant in ${T_EDIT}s (montage-local.png)"
exit 0
