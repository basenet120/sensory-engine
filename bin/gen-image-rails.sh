#!/bin/bash
# gen-image-rails.sh — key-gated direct-API image generator.
# Usage: gen-image-rails.sh <gemini|openai|bfl> "prompt" outfile.png
# Exit codes: 0 ok, 1 error, 2 dormant rail (no key present).
# Rules baked in: model DISCOVERY first (never hardcode IDs), ONE image,
# cheapest settings, BFL signed URL downloaded immediately.
set -u

ENGINE="$HOME/sensory-engine"
if [ -f "$ENGINE/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ENGINE/.env"
  set +a
fi

RAIL="${1:-}"; PROMPT="${2:-}"; OUTFILE="${3:-}"
if [ -z "$RAIL" ] || [ -z "$PROMPT" ] || [ -z "$OUTFILE" ]; then
  echo "usage: gen-image-rails.sh <gemini|openai|bfl> \"prompt\" outfile.png" >&2
  exit 1
fi

# Key presence check WITHOUT echoing the value.
need_key() { # need_key VAR
  if [ -z "$(printenv "$1" 2>/dev/null)" ]; then
    echo "dormant rail — no key ($1 not set; see $ENGINE/RAILS.md)" >&2
    exit 2
  fi
}

PY="$(command -v python3 || true)"
[ -n "$PY" ] || { echo "python3 required for JSON parsing" >&2; exit 1; }

case "$RAIL" in

  gemini)
    need_key GEMINI_API_KEY
    # 1) DISCOVERY — list models, pick a live image-generation model.
    MODEL="$(curl -sf -H "x-goog-api-key: $GEMINI_API_KEY" \
      "https://generativelanguage.googleapis.com/v1beta/models" | "$PY" -c '
import json,sys
d=json.load(sys.stdin)
cands=[m["name"].split("/")[-1] for m in d.get("models",[])
       if "generateContent" in m.get("supportedGenerationMethods",[])
       and "image" in m["name"].lower()]
print(cands[0] if cands else "")')"
    [ -n "$MODEL" ] || { echo "gemini: no image-generation model discovered" >&2; exit 1; }
    echo "discovered model: $MODEL"
    # 2) ONE generation, image modality. (Google output carries SynthID watermark.)
    RESP="$(curl -sf -X POST \
      -H "x-goog-api-key: $GEMINI_API_KEY" -H "Content-Type: application/json" \
      "https://generativelanguage.googleapis.com/v1beta/models/$MODEL:generateContent" \
      -d "$("$PY" -c 'import json,sys; print(json.dumps({
        "contents":[{"parts":[{"text":sys.argv[1]}]}],
        "generationConfig":{"responseModalities":["IMAGE"],"candidateCount":1}}))' "$PROMPT")")" \
      || { echo "gemini: generateContent failed" >&2; exit 1; }
    printf '%s' "$RESP" | "$PY" -c '
import json,sys,base64
d=json.load(sys.stdin)
for c in d.get("candidates",[]):
    for p in c.get("content",{}).get("parts",[]):
        b=p.get("inlineData",{}).get("data")
        if b:
            open(sys.argv[1],"wb").write(base64.b64decode(b)); print("wrote",sys.argv[1]); sys.exit(0)
sys.exit("gemini: no inline image in response")' "$OUTFILE"
    ;;

  openai)
    need_key OPENAI_API_KEY
    # 1) DISCOVERY — list models, pick a live gpt-image id.
    MODEL="$(curl -sf https://api.openai.com/v1/models \
      -H "Authorization: Bearer $OPENAI_API_KEY" | "$PY" -c '
import json,sys
d=json.load(sys.stdin)
cands=sorted(m["id"] for m in d.get("data",[]) if m["id"].startswith("gpt-image"))
print(cands[-1] if cands else "")')"
    [ -n "$MODEL" ] || { echo "openai: no gpt-image model discovered" >&2; exit 1; }
    echo "discovered model: $MODEL"
    # 2) ONE image, quality low (cheapest smoke settings).
    RESP="$(curl -sf https://api.openai.com/v1/images/generations \
      -H "Authorization: Bearer $OPENAI_API_KEY" -H "Content-Type: application/json" \
      -d "$("$PY" -c 'import json,sys; print(json.dumps({
        "model":sys.argv[1],"prompt":sys.argv[2],"n":1,
        "quality":"low","size":"1024x1024"}))' "$MODEL" "$PROMPT")")" \
      || { echo "openai: generation failed" >&2; exit 1; }
    printf '%s' "$RESP" | "$PY" -c '
import json,sys,base64
d=json.load(sys.stdin)
b=(d.get("data") or [{}])[0].get("b64_json")
if not b: sys.exit("openai: no b64_json in response")
open(sys.argv[1],"wb").write(base64.b64decode(b)); print("wrote",sys.argv[1])' "$OUTFILE"
    ;;

  bfl)
    need_key BFL_API_KEY
    # 1) DISCOVERY — endpoint names drift; probe candidates, cheapest first.
    BODY="$("$PY" -c 'import json,sys; print(json.dumps({"prompt":sys.argv[1],"width":1024,"height":1024}))' "$PROMPT")"
    SUBMIT=""
    for EP in flux-2-flex flux-2-pro flux-dev flux-pro-1.1; do
      R="$(curl -s -o /dev/null -w '%{http_code}' -X POST "https://api.bfl.ai/v1/$EP" \
        -H "x-key: $BFL_API_KEY" -H "Content-Type: application/json" -d "$BODY")"
      if [ "$R" = "200" ] || [ "$R" = "402" ]; then SUBMIT="$EP"; break; fi
    done
    [ -n "$SUBMIT" ] || { echo "bfl: no live flux endpoint discovered" >&2; exit 1; }
    echo "discovered endpoint: $SUBMIT"
    RESP="$(curl -sf -X POST "https://api.bfl.ai/v1/$SUBMIT" \
      -H "x-key: $BFL_API_KEY" -H "Content-Type: application/json" -d "$BODY")" \
      || { echo "bfl: submit failed" >&2; exit 1; }
    POLL_URL="$(printf '%s' "$RESP" | "$PY" -c 'import json,sys; print(json.load(sys.stdin).get("polling_url",""))')"
    [ -n "$POLL_URL" ] || { echo "bfl: no polling_url returned" >&2; exit 1; }
    # 2) Poll (async always), then download IMMEDIATELY — signed URL dies in ~10min.
    for _ in $(seq 1 60); do
      sleep 2
      P="$(curl -sf -H "x-key: $BFL_API_KEY" "$POLL_URL")" || continue
      STATUS="$(printf '%s' "$P" | "$PY" -c 'import json,sys; print(json.load(sys.stdin).get("status",""))')"
      if [ "$STATUS" = "Ready" ]; then
        URL="$(printf '%s' "$P" | "$PY" -c 'import json,sys; print(json.load(sys.stdin).get("result",{}).get("sample",""))')"
        [ -n "$URL" ] || { echo "bfl: Ready but no sample URL" >&2; exit 1; }
        curl -sf -o "$OUTFILE" "$URL" && { echo "wrote $OUTFILE"; exit 0; }
        echo "bfl: download failed (signed URL may have expired)" >&2; exit 1
      fi
      case "$STATUS" in Error|Failed|"Content Moderated"|"Request Moderated")
        echo "bfl: generation failed: $STATUS" >&2; exit 1;; esac
    done
    echo "bfl: timed out polling" >&2; exit 1
    ;;

  *)
    echo "unknown rail '$RAIL' (gemini|openai|bfl)" >&2
    exit 1
    ;;
esac
