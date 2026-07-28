#!/bin/bash
# T08-generation — image generation. Free lane (pollinations via gen-image.sh)
# MUST run and carries the pass/fail; paid rails are key-gated and informational.
# Network use is intentional here (this test IS the free API lane).
# usage: bash T08-generation.sh <outdir>
set -u -o pipefail
. "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T08-generation.sh <outdir>}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"   # resolve /tmp symlink for downstream tools
fail() { echo "FAIL: $*" >&2; exit 1; }

# ---------------------------------------------------------------- free lane
PROMPT="a green pyramid on black sand"
IMG="$OUT/pollinations-pyramid.png"
if ! "$HOME/sensory-engine/bin/gen-image.sh" "$PROMPT" "$IMG" 512x512 \
     > "$OUT/gen-image.log" 2>&1; then
  # gen-image.sh already retried pollinations twice internally. Distinguish a
  # network outage (SKIP) from a broken pipeline (FAIL):
  reachable=0
  for attempt in 1 2; do
    if curl -s --max-time 20 -o /dev/null "https://image.pollinations.ai/"; then
      reachable=1; break
    fi
    sleep 3
  done
  if [ "$reachable" -eq 0 ]; then
    echo "SKIP: network unavailable (image.pollinations.ai unreachable after 2 attempts)"
    exit 77
  fi
  cat "$OUT/gen-image.log" >&2
  fail "gen-image.sh failed even though image.pollinations.ai is reachable"
fi

magick identify "$IMG" > "$OUT/identify.txt" || fail "generated image does not decode"
DIMS=$(magick identify -format '%w %h' "$IMG")
W=${DIMS% *}; H=${DIMS#* }
[ "$W" -ge 504 ] && [ "$W" -le 520 ] || fail "width $W outside 512+/-8"
[ "$H" -ge 504 ] && [ "$H" -le 520 ] || fail "height $H outside 512+/-8"
echo "[T08] free lane ok: $(cat "$OUT/identify.txt")"

# ------------------------------------------------------- key-gated paid rails
# With zero keys these print dormant lines only; they never fail the free-lane
# pass. With a key present, a rail failure IS a test failure (honest signal).
RAILS_RUN=""

if [ -n "${CLOUDFLARE_API_TOKEN:-}" ] && [ -n "${CLOUDFLARE_ACCOUNT_ID:-}" ]; then
  echo "[T08] rail cloudflare: key present, running flux-1-schnell (one image)"
  # discovery is mandatory (RAILS.md): pick the schnell id from live results
  curl -sS --max-time 60 -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
    "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/models/search?search=flux" \
    > "$OUT/cf-models.json" || fail "cloudflare model discovery failed"
  CF_MODEL=$("$VENV/bin/python" -c '
import json,sys
d=json.load(open(sys.argv[1]))
ids=[m["name"] for m in d.get("result",[]) if "schnell" in m.get("name","")]
print(ids[0] if ids else "")' "$OUT/cf-models.json")
  [ -n "$CF_MODEL" ] || fail "no flux-schnell model in cloudflare discovery"
  curl -sS --max-time 120 -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
    -H "Content-Type: application/json" -d "{\"prompt\":\"$PROMPT\"}" \
    "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/run/$CF_MODEL" \
    > "$OUT/cf-raw.bin" || fail "cloudflare run failed"
  # response is binary PNG or JSON {result:{image:<b64>}} depending on model
  if ! magick identify "$OUT/cf-raw.bin" >/dev/null 2>&1; then
    "$VENV/bin/python" -c '
import json,base64,sys
d=json.load(open(sys.argv[1]))
open(sys.argv[2],"wb").write(base64.b64decode(d["result"]["image"]))' \
      "$OUT/cf-raw.bin" "$OUT/cloudflare-flux.png" || fail "cloudflare b64 decode failed"
  else
    cp "$OUT/cf-raw.bin" "$OUT/cloudflare-flux.png"
  fi
  magick identify "$OUT/cloudflare-flux.png" || fail "cloudflare image does not decode"
  RAILS_RUN="$RAILS_RUN cloudflare"
else
  echo "[T08] rail cloudflare: dormant (no key)"
fi

if [ -n "${FAL_KEY:-}" ]; then
  echo "[T08] rail fal: key present, running schnell-class smoke (one image)"
  # discovery per RAILS.md is the MCP search_models tool; the verified direct
  # smoke shape is fal.run flux/schnell with num_images=1 (cheapest settings)
  curl -sS --max-time 120 -H "Authorization: Key $FAL_KEY" -H "Content-Type: application/json" \
    -d "{\"prompt\":\"$PROMPT\",\"num_images\":1}" \
    "https://fal.run/fal-ai/flux/schnell" > "$OUT/fal-resp.json" || fail "fal run failed"
  FAL_URL=$("$VENV/bin/python" -c '
import json,sys; print(json.load(open(sys.argv[1]))["images"][0]["url"])' "$OUT/fal-resp.json") \
    || fail "fal response had no image url"
  curl -sS --max-time 120 -o "$OUT/fal-schnell.png" "$FAL_URL" || fail "fal image download failed"
  magick identify "$OUT/fal-schnell.png" || fail "fal image does not decode"
  RAILS_RUN="$RAILS_RUN fal"
else
  echo "[T08] rail fal: dormant (no key)"
fi

if [ -n "${GEMINI_API_KEY:-}" ]; then
  echo "[T08] rail gemini: key present, list-models discovery + one image"
  curl -sS --max-time 60 -H "x-goog-api-key: $GEMINI_API_KEY" \
    "https://generativelanguage.googleapis.com/v1beta/models" > "$OUT/gemini-models.json" \
    || fail "gemini list-models failed"
  grep -q '"models"' "$OUT/gemini-models.json" || fail "gemini discovery returned no model list"
  "$HOME/sensory-engine/bin/gen-image-rails.sh" gemini "$PROMPT" "$OUT/gemini-smoke.png" \
    || fail "gen-image-rails.sh gemini failed"
  magick identify "$OUT/gemini-smoke.png" || fail "gemini image does not decode"
  RAILS_RUN="$RAILS_RUN gemini"
else
  echo "[T08] rail gemini: dormant (no key)"
fi

if [ -n "${OPENAI_API_KEY:-}" ]; then
  echo "[T08] rail openai: key present, list-models discovery + one low-quality image"
  curl -sS --max-time 60 -H "Authorization: Bearer $OPENAI_API_KEY" \
    "https://api.openai.com/v1/models" > "$OUT/openai-models.json" \
    || fail "openai list-models failed"
  grep -q '"data"' "$OUT/openai-models.json" || fail "openai discovery returned no model list"
  "$HOME/sensory-engine/bin/gen-image-rails.sh" openai "$PROMPT" "$OUT/openai-smoke.png" \
    || fail "gen-image-rails.sh openai failed"
  magick identify "$OUT/openai-smoke.png" || fail "openai image does not decode"
  RAILS_RUN="$RAILS_RUN openai"
else
  echo "[T08] rail openai: dormant (no key)"
fi

[ -n "$RAILS_RUN" ] || RAILS_RUN=" none (all dormant)"
echo "PROOF: free lane generated ${W}x${H} decodable PNG (512x512 +/-8) via gen-image.sh; paid rails run:${RAILS_RUN}"
exit 0
