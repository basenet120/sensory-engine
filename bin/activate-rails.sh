#!/bin/bash
# activate-rails.sh — probe which paid-rail keys are present and print status.
# NEVER prints key values (uses printenv -> present/absent only).
# Zero keys present => clean all-dormant table, exit 0.
set -u

ENGINE="$HOME/sensory-engine"

# Pick up keys from .env if it exists (values stay in this process only).
if [ -f "$ENGINE/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ENGINE/.env"
  set +a
fi

# has VAR -> 0 if set AND non-empty, without ever echoing the value.
has() { [ -n "$(printenv "$1" 2>/dev/null)" ]; }

ACTIVE_COUNT=0
declare -a ACTIVE_RAILS=()

row() { # row <rail> <envvars-label> <status>
  printf '%-14s %-42s %s\n' "$1" "$2" "$3"
}

status_of() { # status_of <var...> ; all vars must be present
  local v ok=1
  for v in "$@"; do has "$v" || ok=0; done
  if [ "$ok" = 1 ]; then echo "ACTIVE"; else echo "dormant"; fi
}

echo "Sensory Engine — paid-rail status ($(date '+%Y-%m-%d %H:%M'))"
echo "Key file: $ENGINE/.env $( [ -f "$ENGINE/.env" ] && echo '(loaded)' || echo '(absent — copy .env.template)')"
echo
row "RAIL" "KEY VAR(S)" "STATUS"
row "----" "----------" "------"

check() { # check <rail> <label> <var...>
  local rail="$1" label="$2"; shift 2
  local st; st="$(status_of "$@")"
  row "$rail" "$label" "$st"
  if [ "$st" = "ACTIVE" ]; then
    ACTIVE_COUNT=$((ACTIVE_COUNT + 1))
    ACTIVE_RAILS+=("$rail")
  fi
}

check gemini     "GEMINI_API_KEY"                          GEMINI_API_KEY
check openai     "OPENAI_API_KEY"                          OPENAI_API_KEY
check fal        "FAL_KEY"                                 FAL_KEY
check replicate  "REPLICATE_API_TOKEN"                     REPLICATE_API_TOKEN
check bfl        "BFL_API_KEY"                             BFL_API_KEY
check runway     "RUNWAYML_API_SECRET"                     RUNWAYML_API_SECRET
check hf         "HF_TOKEN"                                HF_TOKEN
check groq       "GROQ_API_KEY"                            GROQ_API_KEY
check cloudflare "CLOUDFLARE_API_TOKEN+CLOUDFLARE_ACCOUNT_ID" CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID
check together   "TOGETHER_API_KEY"                        TOGETHER_API_KEY

echo
if [ "$ACTIVE_COUNT" = 0 ]; then
  echo "All rails dormant. Add keys to $ENGINE/.env (see .env.template, RAILS.md)."
  exit 0
fi

echo "$ACTIVE_COUNT rail(s) ACTIVE. Commands below are PRINTED, not run:"
echo

for rail in "${ACTIVE_RAILS[@]}"; do
  case "$rail" in
    gemini)
      cat <<'EOF'
== gemini ==
  activate (mcp-image MCP, Nano Banana gen+edit):
    claude mcp add mcp-image --env GEMINI_API_KEY=$GEMINI_API_KEY --env IMAGE_OUTPUT_DIR=$HOME/sensory-engine/assets/generated -- npx -y mcp-image
  smoke:
    curl -s -H "x-goog-api-key: $GEMINI_API_KEY" "https://generativelanguage.googleapis.com/v1beta/models" | head -c 400
    gen-image-rails.sh gemini "a red cube on white" /tmp/gemini-smoke.png
EOF
      ;;
    openai)
      cat <<'EOF'
== openai ==
  smoke:
    curl -s https://api.openai.com/v1/models -H "Authorization: Bearer $OPENAI_API_KEY" | head -c 400
    gen-image-rails.sh openai "a red cube on white" /tmp/openai-smoke.png
EOF
      ;;
    fal)
      cat <<'EOF'
== fal ==
  activate (MCP; note: --header expands into ~/.claude.json plaintext — prefer '${FAL_KEY}' unexpanded form):
    claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp --header "Authorization: Bearer $FAL_KEY"
  smoke:
    curl -s -H "Authorization: Key $FAL_KEY" -H "Content-Type: application/json" "https://fal.run/fal-ai/flux/schnell" -d '{"prompt":"red cube","num_images":1}'
EOF
      ;;
    replicate)
      cat <<'EOF'
== replicate ==
  activate (local stdio MCP, headless-safe — NOT the OAuth remote):
    claude mcp add replicate --env REPLICATE_API_TOKEN=$REPLICATE_API_TOKEN -- npx -y replicate-mcp
  smoke:
    curl -s -H "Authorization: Bearer $REPLICATE_API_TOKEN" https://api.replicate.com/v1/account
EOF
      ;;
    bfl)
      cat <<'EOF'
== bfl ==
  smoke (async submit->poll; signed URL expires ~10min — download immediately):
    gen-image-rails.sh bfl "a red cube on white" /tmp/bfl-smoke.png
EOF
      ;;
    runway)
      cat <<'EOF'
== runway ==
  smoke (literal header X-Runway-Version: 2024-11-06 is required):
    curl -s https://api.dev.runwayml.com/v1/organization -H "Authorization: Bearer $RUNWAYML_API_SECRET" -H "X-Runway-Version: 2024-11-06"
EOF
      ;;
    hf)
      cat <<'EOF'
== hf ==
  activate (MCP):
    claude mcp add hf-mcp-server -t http https://huggingface.co/mcp -H "Authorization: Bearer $HF_TOKEN"
  smoke:
    curl -s -H "Authorization: Bearer $HF_TOKEN" https://huggingface.co/api/whoami-v2
EOF
      ;;
    groq)
      cat <<'EOF'
== groq ==
  smoke (free Llama-4 vision lane):
    curl -s https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY" | head -c 400
EOF
      ;;
    cloudflare)
      cat <<'EOF'
== cloudflare ==
  smoke (free FLUX-schnell, 10k neurons/day):
    curl -s -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" "https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/models/search?search=flux" | head -c 400
EOF
      ;;
    together)
      cat <<'EOF'
== together ==
  smoke:
    curl -s https://api.together.xyz/v1/models -H "Authorization: Bearer $TOGETHER_API_KEY" | head -c 400
EOF
      ;;
  esac
  echo
done

echo "Full per-rail docs, API shapes, and cost guardrails: $ENGINE/RAILS.md"
exit 0
