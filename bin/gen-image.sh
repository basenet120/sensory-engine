#!/usr/bin/env bash
# gen-image.sh — escalation-ladder image generator for the Sensory Engine.
# usage: gen-image.sh "prompt" out.png [WxH]
# Lanes: cloudflare (if CLOUDFLARE_API_TOKEN + CLOUDFLARE_ACCOUNT_ID set) -> pollinations (free, no key).
set -euo pipefail

usage() { echo "usage: gen-image.sh \"prompt\" out.png [WxH]" >&2; exit 2; }

[ $# -ge 2 ] || usage
PROMPT="$1"
OUT="$2"
SIZE="${3:-1024x1024}"
W="${SIZE%x*}"
H="${SIZE#*x}"
case "$W$H" in *[!0-9]*) echo "[gen-image] bad size '$SIZE' (expected WxH, e.g. 1024x1024)" >&2; exit 2;; esac

TMP="$(mktemp "${TMPDIR:-/tmp}/gen-image.XXXXXX")"
trap 'rm -f "$TMP"' EXIT

urlencode() {
  local s="$1" out="" c i
  for (( i=0; i<${#s}; i++ )); do
    c="${s:$i:1}"
    case "$c" in
      [a-zA-Z0-9.~_-]) out+="$c" ;;
      *) out+=$(printf '%%%02X' "'$c") ;;
    esac
  done
  printf '%s' "$out"
}

lane=""
if [ -n "${CLOUDFLARE_API_TOKEN:-}" ] && [ -n "${CLOUDFLARE_ACCOUNT_ID:-}" ]; then
  lane="cloudflare"
  echo "[gen-image] lane: cloudflare" >&2
  BODY="$(mktemp "${TMPDIR:-/tmp}/gen-image-cf.XXXXXX")"
  trap 'rm -f "$TMP" "$BODY"' EXIT
  # JSON-escape the prompt minimally (backslash, quote, newlines)
  ESC_PROMPT=$(printf '%s' "$PROMPT" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n' ' ')
  HTTP=$(curl -sS --max-time 120 -o "$BODY" -w '%{http_code}' \
    -X POST "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/ai/run/@cf/black-forest-labs/flux-1-schnell" \
    -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    -H "Content-Type: application/json" \
    -d "{\"prompt\": \"${ESC_PROMPT}\"}") || HTTP="000"
  if [ "$HTTP" = "200" ]; then
    # result.image is base64
    if command -v python3 >/dev/null 2>&1; then
      python3 - "$BODY" "$TMP" <<'PY' || true
import sys, json, base64
try:
    data = json.load(open(sys.argv[1]))
    img = data["result"]["image"]
    open(sys.argv[2], "wb").write(base64.b64decode(img))
except Exception as e:
    print(f"[gen-image] cloudflare decode failed: {e}", file=sys.stderr)
    sys.exit(1)
PY
    fi
  else
    echo "[gen-image] cloudflare HTTP $HTTP, falling back to pollinations" >&2
    lane=""
  fi
  if [ "$lane" = "cloudflare" ] && ! magick identify "$TMP" >/dev/null 2>&1; then
    echo "[gen-image] cloudflare output not a decodable image, falling back to pollinations" >&2
    lane=""
  fi
fi

if [ -z "$lane" ]; then
  lane="pollinations"
  echo "[gen-image] lane: pollinations" >&2
  ENC=$(urlencode "$PROMPT")
  URL="https://image.pollinations.ai/prompt/${ENC}?width=${W}&height=${H}&nologo=true"
  ok=0
  for attempt in 1 2; do
    HTTP=$(curl -sS -L --max-time 150 -o "$TMP" -w '%{http_code}' "$URL") || HTTP="000"
    if [ "$HTTP" = "200" ]; then ok=1; break; fi
    echo "[gen-image] pollinations attempt $attempt failed (HTTP $HTTP)" >&2
    sleep 5
  done
  if [ $ok -ne 1 ]; then
    echo "[gen-image] pollinations failed after 2 attempts" >&2
    exit 1
  fi
fi

if ! magick identify "$TMP" >/dev/null 2>&1; then
  echo "[gen-image] output is not a decodable image (lane: $lane)" >&2
  head -c 200 "$TMP" >&2 || true
  echo >&2
  exit 1
fi

# Honor the requested WxH regardless of lane: Cloudflare flux-1-schnell ignores
# size params and always returns 1024x1024 — resize so the documented contract
# (arg 3 = output size) holds on every lane.
ACTUAL=$(magick identify -format '%wx%h' "$TMP")
if [ "$ACTUAL" != "${W}x${H}" ]; then
  echo "[gen-image] lane returned ${ACTUAL}, resizing to ${W}x${H}" >&2
  magick "$TMP" -resize "${W}x${H}^" -gravity center -extent "${W}x${H}" "$TMP.resized" && mv "$TMP.resized" "$TMP"
fi

# Convert to requested output format/extension (pollinations returns JPEG regardless of extension)
case "$OUT" in
  *.jpg|*.jpeg|*.JPG|*.JPEG)
    mv "$TMP" "$OUT" ;;
  *)
    magick "$TMP" "$OUT" ;;
esac
trap - EXIT
rm -f "$TMP" "${BODY:-}" 2>/dev/null || true

magick identify "$OUT" >&2
echo "$OUT"
