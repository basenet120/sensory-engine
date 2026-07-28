#!/bin/bash
# rails.sh — audio rail status + activation helper (Sensory Engine part 2).
# NEVER prints key values. NEVER executes network calls — "activate" only PRINTS
# the smoke-test commands. Docs: $HOME/sensory-engine/audio/RAILS.md
set -euo pipefail

ENV_FILE="$HOME/sensory-engine/.env"
[ -f "$ENV_FILE" ] && { set -a; . "$ENV_FILE"; set +a; }

# rail|KEY_VAR|where-to-get
RAILS="groq|GROQ_API_KEY|https://console.groq.com/keys (free, no card)
gemini|GEMINI_API_KEY|https://aistudio.google.com/apikey (free tier)
elevenlabs|ELEVENLABS_API_KEY|https://elevenlabs.io profile -> API keys (free 10k credits/mo)
openai|OPENAI_API_KEY|https://platform.openai.com/api-keys (paid only)
deepgram|DEEPGRAM_API_KEY|https://console.deepgram.com (\$200 signup credit, no card)
assemblyai|ASSEMBLYAI_API_KEY|https://www.assemblyai.com dashboard (185h free, no card)
stability|STABILITY_API_KEY|https://platform.stability.ai (trial credits only)
replicate|REPLICATE_API_TOKEN|https://replicate.com/account/api-tokens (card required)
acoustid|ACOUSTID_API_KEY|https://acoustid.org/new-application (genuinely free)
freesound|FREESOUND_API_KEY|https://freesound.org/apiv2/apply (genuinely free)"

usage() {
  echo "usage: rails.sh status | rails.sh activate <rail>"
  echo "rails: $(echo "$RAILS" | cut -d'|' -f1 | tr '\n' ' ')(suno: not wireable — no public API)"
}

cmd="${1:-}"
case "$cmd" in
status)
  printf '%-12s %-22s %s\n' "RAIL" "KEY VAR" "STATE"
  printf '%-12s %-22s %s\n' "----" "-------" "-----"
  while IFS='|' read -r rail var _where; do
    if printenv "$var" >/dev/null 2>&1 && [ -n "$(printenv "$var")" ]; then
      state="LIVE"
    else
      state="DORMANT"
    fi
    printf '%-12s %-22s %s\n' "$rail" "$var" "$state"
  done <<< "$RAILS"
  printf '%-12s %-22s %s\n' "suno" "(none)" "NOT-WIREABLE (no public API; see RAILS.md)"
  exit 0
  ;;
activate)
  rail="${2:-}"
  [ -z "$rail" ] && { usage; exit 2; }
  line="$(echo "$RAILS" | grep "^${rail}|" || true)"
  if [ -z "$line" ]; then
    if [ "$rail" = "suno" ]; then
      echo "suno: DO NOT WIRE — no public API (invite-only partner program, July 2026)."
      echo "All pip/npm 'suno-api' packages are ToS-violating scrapers. Music -> local ladder."
      exit 2
    fi
    echo "unknown rail: $rail"
    usage
    exit 2
  fi
  var="$(echo "$line" | cut -d'|' -f2)"
  where="$(echo "$line" | cut -d'|' -f3)"
  if ! printenv "$var" >/dev/null 2>&1 || [ -z "$(printenv "$var")" ]; then
    echo "$rail is DORMANT: $var is not set."
    echo "Get a key: $where"
    echo "Then add it to $ENV_FILE (copy from .env.template, chmod 600) and re-run."
    exit 2
  fi
  echo "$rail: key present ($var). Smoke-test commands (PRINTED ONLY — run them yourself):"
  echo ""
  case "$rail" in
  groq)
    cat <<'EOF'
# 1. discover live model ids (mandatory — ids drift):
curl -s https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY" | jq -r '.data[].id'
# 2. transcribe the 6s fixture (expect "The kingfisher dives at dawn..."):
curl -s https://api.groq.com/openai/v1/audio/transcriptions \
  -H "Authorization: Bearer $GROQ_API_KEY" \
  -F model=whisper-large-v3-turbo \
  -F file=@"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .text
# guardrails: ~8h audio/day free; 25MB/upload -> chunk with: ffmpeg -f segment -segment_time 600 (16kHz mono flac)
EOF
    ;;
  gemini)
    cat <<'EOF'
# 1. discover current flash/tts models (mandatory):
curl -s "https://generativelanguage.googleapis.com/v1beta/models?key=$GEMINI_API_KEY" | jq -r '.models[].name' | grep -Ei 'flash|tts'
# 2. TTS smoke (response = base64 PCM inside JSON; substitute a discovered flash-tts model id):
curl -s "https://generativelanguage.googleapis.com/v1beta/models/<flash-tts-model>:generateContent?key=$GEMINI_API_KEY" \
  -H 'Content-Type: application/json' \
  -d '{"contents":[{"parts":[{"text":"Say: the kingfisher returns at dusk."}]}],"generationConfig":{"responseModalities":["AUDIO"]}}' \
  | jq -r '.candidates[0].content.parts[0].inlineData.data' | base64 -d > /tmp/g.pcm
ffmpeg -y -f s16le -ar 24000 -ac 1 -i /tmp/g.pcm "$AUDIO_GEN/gemini-tts-smoke.wav"
# guardrails: >20MB audio must use Files API; 32 tokens per audio-second.
EOF
    ;;
  elevenlabs)
    cat <<'EOF'
# ALWAYS FIRST (0 credits) — free tier can be auto-disabled from datacenter IPs; surface errors verbatim:
curl -s https://api.elevenlabs.io/v1/user -H "xi-api-key: $ELEVENLABS_API_KEY" | jq .
# MCP wiring (BASE_PATH mandatory — default output is ~/Desktop):
claude mcp add elevenlabs -e ELEVENLABS_API_KEY=$ELEVENLABS_API_KEY \
  -e ELEVENLABS_MCP_BASE_PATH=$HOME/sensory-engine/audio/assets/generated -- uvx elevenlabs-mcp
# guardrails: 10k credits/mo, non-commercial+attribution on free; /v1/music is PAID-ONLY — do not touch.
EOF
    ;;
  openai)
    cat <<'EOF'
# TTS (paid):
curl -s https://api.openai.com/v1/audio/speech -H "Authorization: Bearer $OPENAI_API_KEY" \
  -H 'Content-Type: application/json' \
  -d '{"model":"gpt-4o-mini-tts","voice":"alloy","input":"The kingfisher dives at dawn."}' \
  -o "$AUDIO_GEN/openai-tts-smoke.mp3"
# ASR (paid):
curl -s https://api.openai.com/v1/audio/transcriptions -H "Authorization: Bearer $OPENAI_API_KEY" \
  -F model=whisper-1 -F file=@"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .text
EOF
    ;;
  deepgram)
    cat <<'EOF'
curl -s "https://api.deepgram.com/v1/listen?model=nova-3&smart_format=true" \
  -H "Authorization: Token $DEEPGRAM_API_KEY" -H 'Content-Type: audio/wav' \
  --data-binary @"$HOME/sensory-engine/assets/test/fixture-speech.wav" \
  | jq -r '.results.channels[0].alternatives[0].transcript'
# guardrails: $200 signup credit (~430h) is finite and non-renewing.
EOF
    ;;
  assemblyai)
    cat <<'EOF'
# async: upload -> submit -> poll
UP=$(curl -s https://api.assemblyai.com/v2/upload -H "authorization: $ASSEMBLYAI_API_KEY" \
     --data-binary @"$HOME/sensory-engine/assets/test/fixture-speech.wav" | jq -r .upload_url)
ID=$(curl -s https://api.assemblyai.com/v2/transcript -H "authorization: $ASSEMBLYAI_API_KEY" \
     -H 'content-type: application/json' -d "{\"audio_url\":\"$UP\"}" | jq -r .id)
curl -s https://api.assemblyai.com/v2/transcript/$ID -H "authorization: $ASSEMBLYAI_API_KEY" | jq -r .status,.text
EOF
    ;;
  stability)
    cat <<'EOF'
# ONE short generation only — trial credits cover ~1-3 runs total:
curl -s https://api.stability.ai/v2beta/audio/stable-audio-2/text-to-audio \
  -H "Authorization: Bearer $STABILITY_API_KEY" -H 'Accept: audio/*' \
  -F prompt='soft rain on a tin roof' -F duration=20 -F output_format=mp3 \
  -o "$AUDIO_GEN/stability-smoke.mp3"
EOF
    ;;
  replicate)
    cat <<'EOF'
# free metadata GET (actual runs bill ~$0.11 each — do not submit predictions casually):
curl -s https://api.replicate.com/v1/models/meta/musicgen \
  -H "Authorization: Bearer $REPLICATE_API_TOKEN" | jq -r .name,.latest_version.id
EOF
    ;;
  acoustid)
    cat <<'EOF'
eval $(fpcalc -json song.mp3 | jq -r '"DUR=\(.duration|floor) FP=\(.fingerprint)"')
curl -s "https://api.acoustid.org/v2/lookup?client=$ACOUSTID_API_KEY&meta=recordings+releasegroups&duration=$DUR&fingerprint=$FP" | jq .
# guardrails: ~3 req/s rate limit; genuinely free.
EOF
    ;;
  freesound)
    cat <<'EOF'
# ALWAYS filter license (CC0 shown; use license:"Attribution" for CC-BY + credit in ledger):
curl -s "https://freesound.org/apiv2/search/text/?query=door+creak&filter=license:%22Creative%20Commons%200%22&fields=id,name,license,previews&token=$FREESOUND_API_KEY" | jq '.results[:3]'
EOF
    ;;
  esac
  echo ""
  echo "After any generation: verify_audio.sh <file> and append a row to \$AUDIO_LEDGER (see LICENSES.md)."
  exit 0
  ;;
*)
  usage
  exit 2
  ;;
esac
