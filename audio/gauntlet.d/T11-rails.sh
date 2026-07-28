#!/bin/bash
# T11-rails.sh <outdir> — dormant-rail smoke test.
# rails.sh status must exit 0 and list every rail; any rail whose key IS present
# gets its minimal documented probe (per audio/RAILS.md). Zero keys => all
# DORMANT => exit 0 (the dormant table itself is the assertion — NOT a SKIP).
set -euo pipefail
source "$HOME/sensory-engine/audio/bin/env.sh"

OUT="${1:?usage: bash T11-rails.sh <outdir>}"
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
fail() { echo "FAIL(T11): $*" >&2; exit 1; }

# keys live in .env — load exactly like rails.sh does, so our printenv view matches
ENV_FILE="$HOME/sensory-engine/.env"
[ -f "$ENV_FILE" ] && { set -a; . "$ENV_FILE"; set +a; }

# ---- 1) rails.sh status: exit 0 + full table ---------------------------------
STATUS=$("$AUDIO/bin/rails.sh" status) || fail "rails.sh status exited nonzero"
printf '%s\n' "$STATUS" > "$OUT/rails-status.txt"
# Authoritative rail|KEY list (mirrors the RAILS table inside rails.sh)
RAILS="groq|GROQ_API_KEY
gemini|GEMINI_API_KEY
elevenlabs|ELEVENLABS_API_KEY
openai|OPENAI_API_KEY
deepgram|DEEPGRAM_API_KEY
assemblyai|ASSEMBLYAI_API_KEY
stability|STABILITY_API_KEY
replicate|REPLICATE_API_TOKEN
acoustid|ACOUSTID_API_KEY
freesound|FREESOUND_API_KEY"
while IFS='|' read -r rail var; do
  echo "$STATUS" | grep -Eq "^${rail}[[:space:]]+${var}[[:space:]]+(LIVE|DORMANT)" \
    || fail "rails.sh status table missing rail '$rail' ($var)"
done <<< "$RAILS"
echo "$STATUS" | grep -q "^suno .*NOT-WIREABLE" || fail "status table missing suno NOT-WIREABLE row"

# ---- 2) per-rail probes (only when a key is actually present) ----------------
LIVE=0; DORMANT=0; FAILED=0
CURL=(curl -sS --max-time 30)

http_get() { # http_get <name> <url> [curl args...] -> body in $OUT/probe-<name>.json, echoes http code
  local name="$1" url="$2"; shift 2
  "${CURL[@]}" -o "$OUT/probe-$name.json" -w '%{http_code}' "$@" "$url" 2>/dev/null || echo "000"
}

make_clip() { # 5 s speech clip for ASR probes, synthesized fresh
  [ -s "$OUT/probe-clip.wav" ] && return 0
  # deterministic piper flags: default sampling varies renders run-to-run and
  # once produced a clip Groq heard as "Cainfisher" (proven 2026-07-28)
  echo "The kingfisher dives at dawn and the sensory engine listens closely." \
    | piper -m "$AUDIO/assets/models/piper/en_US-lessac-medium.onnx" \
      --noise-scale 0 --noise-w-scale 0 -f "$OUT/probe-clip-raw.wav" >/dev/null 2>&1
  ffmpeg -y -v error -i "$OUT/probe-clip-raw.wav" -t 5 -ac 1 -ar 16000 "$OUT/probe-clip.wav"
}

probe() { # probe <rail> -> 0 LIVE / 1 FAIL. Minimal documented probes per RAILS.md.
  local rail="$1" code
  case "$rail" in
  groq)
    make_clip
    # ASR: one transcription of the 5 s clip (model per RAILS.md smoke test)
    code=$("${CURL[@]}" -o "$OUT/probe-groq-asr.json" -w '%{http_code}' \
      https://api.groq.com/openai/v1/audio/transcriptions \
      -H "Authorization: Bearer $GROQ_API_KEY" \
      -F model=whisper-large-v3-turbo -F file=@"$OUT/probe-clip.wav" 2>/dev/null || echo 000)
    [ "$code" = "200" ] || { echo "[T11] groq ASR http $code"; return 1; }
    # word-recovery count, not a single make-or-break noun (whisper once heard
    # "Cainfisher" — proper-noun-ish words are the least reliable to grep)
    python3 -c "
import json, sys
text = json.load(open('$OUT/probe-groq-asr.json')).get('text','').lower()
words = ['dives','dawn','sensory','engine','listens','closely']
hits = sum(w in text for w in words)
sys.exit(0 if hits >= 4 else 1)" || { echo "[T11] groq transcript recovered <4/6 content words"; return 1; }
    # TTS: 5 words via discovered orpheus model id (ids drift — discover first)
    code=$(http_get groq-models https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY")
    [ "$code" = "200" ] || { echo "[T11] groq models http $code"; return 1; }
    local tts_model
    tts_model=$(python3 -c "import json;print(next((m['id'] for m in json.load(open('$OUT/probe-groq-models.json'))['data'] if 'orpheus' in m['id'].lower()),''))")
    [ -n "$tts_model" ] || { echo "[T11] no orpheus TTS model listed"; return 1; }
    code=$("${CURL[@]}" -o "$OUT/probe-groq-tts.wav" -w '%{http_code}' \
      https://api.groq.com/openai/v1/audio/speech \
      -H "Authorization: Bearer $GROQ_API_KEY" -H 'Content-Type: application/json' \
      -d "{\"model\":\"$tts_model\",\"voice\":\"autumn\",\"input\":\"The kingfisher returns at dusk.\",\"response_format\":\"wav\"}" 2>/dev/null || echo 000)
    [ "$code" = "200" ] || { echo "[T11] groq TTS http $code"; return 1; }
    "$AUDIO/bin/verify_audio.sh" "$OUT/probe-groq-tts.wav" 0.5 >/dev/null || return 1
    ;;
  gemini)
    # TTS decode chain on 5 words: discover flash-tts model -> base64 PCM -> wav
    code=$(http_get gemini-models "https://generativelanguage.googleapis.com/v1beta/models?key=$GEMINI_API_KEY")
    [ "$code" = "200" ] || { echo "[T11] gemini models http $code"; return 1; }
    local gm
    gm=$(python3 -c "import json;ms=[m['name'] for m in json.load(open('$OUT/probe-gemini-models.json'))['models'] if 'tts' in m['name'].lower() and 'flash' in m['name'].lower()];print(ms[0] if ms else '')")
    [ -n "$gm" ] || { echo "[T11] no flash-tts model listed"; return 1; }
    code=$("${CURL[@]}" -o "$OUT/probe-gemini-tts.json" -w '%{http_code}' \
      "https://generativelanguage.googleapis.com/v1beta/${gm}:generateContent?key=$GEMINI_API_KEY" \
      -H 'Content-Type: application/json' \
      -d '{"contents":[{"parts":[{"text":"Say: the kingfisher returns at dusk."}]}],"generationConfig":{"responseModalities":["AUDIO"]}}' 2>/dev/null || echo 000)
    [ "$code" = "200" ] || { echo "[T11] gemini TTS http $code"; return 1; }
    python3 -c "import json,base64;open('$OUT/probe-gemini.pcm','wb').write(base64.b64decode(json.load(open('$OUT/probe-gemini-tts.json'))['candidates'][0]['content']['parts'][0]['inlineData']['data']))" \
      || { echo "[T11] gemini TTS payload decode failed"; return 1; }
    ffmpeg -y -v error -f s16le -ar 24000 -ac 1 -i "$OUT/probe-gemini.pcm" "$OUT/probe-gemini-tts.wav"
    "$AUDIO/bin/verify_audio.sh" "$OUT/probe-gemini-tts.wav" 0.5 >/dev/null || return 1
    ;;
  elevenlabs)
    # tier check ONLY (0 credits): GET /v1/user
    code=$(http_get elevenlabs https://api.elevenlabs.io/v1/user -H "xi-api-key: $ELEVENLABS_API_KEY")
    [ "$code" = "200" ] && grep -q subscription "$OUT/probe-elevenlabs.json" ;;
  openai)
    code=$(http_get openai https://api.openai.com/v1/models -H "Authorization: Bearer $OPENAI_API_KEY")
    [ "$code" = "200" ] ;;
  deepgram)
    code=$(http_get deepgram https://api.deepgram.com/v1/projects -H "Authorization: Token $DEEPGRAM_API_KEY")
    [ "$code" = "200" ] ;;
  assemblyai)
    code=$(http_get assemblyai "https://api.assemblyai.com/v2/transcript?limit=1" -H "authorization: $ASSEMBLYAI_API_KEY")
    [ "$code" = "200" ] ;;
  stability)
    code=$(http_get stability https://api.stability.ai/v1/user/account -H "Authorization: Bearer $STABILITY_API_KEY")
    [ "$code" = "200" ] ;;
  replicate)
    code=$(http_get replicate https://api.replicate.com/v1/account -H "Authorization: Bearer $REPLICATE_API_TOKEN")
    [ "$code" = "200" ] ;;
  acoustid)
    # no auth-ping endpoint; a lookup with the client key must return status ok.
    # A REAL fingerprint is required — fake ones (e.g. "AQAAAA") return
    # status=error "invalid fingerprint" (proven live 2026-07-28). fpcalc needs
    # >=3-4s audio; 0 matches on synthetic audio is still status ok.
    fpcalc -json "$AUDIO_TEST/fixture-2speakers.wav" > "$OUT/probe-acoustid-fp.json" 2>/dev/null || return 1
    local fp dur
    fp=$(python3 -c "import json;print(json.load(open('$OUT/probe-acoustid-fp.json'))['fingerprint'])") || return 1
    dur=$(python3 -c "import json;print(int(json.load(open('$OUT/probe-acoustid-fp.json'))['duration']))") || return 1
    code=$(curl -s -o "$OUT/probe-acoustid.json" -w '%{http_code}' --max-time 20 \
      --data-urlencode "client=$ACOUSTID_API_KEY" --data-urlencode "duration=$dur" \
      --data-urlencode "fingerprint=$fp" "https://api.acoustid.org/v2/lookup")
    [ "$code" = "200" ] && python3 -c "import json,sys;sys.exit(0 if json.load(open('$OUT/probe-acoustid.json')).get('status')=='ok' else 1)" ;;
  freesound)
    code=$(http_get freesound "https://freesound.org/apiv2/search/text/?query=test&fields=id&token=$FREESOUND_API_KEY")
    [ "$code" = "200" ] ;;
  esac
}

while IFS='|' read -r rail var; do
  if printenv "$var" >/dev/null 2>&1 && [ -n "$(printenv "$var")" ]; then
    if probe "$rail"; then
      echo "[T11] rail $rail: LIVE"; LIVE=$((LIVE+1))
    else
      echo "[T11] rail $rail: FAIL (key present, probe failed — see $OUT/probe-$rail*.json)"; FAILED=$((FAILED+1))
    fi
  else
    echo "[T11] rail $rail: DORMANT"; DORMANT=$((DORMANT+1))
  fi
done <<< "$RAILS"

[ "$FAILED" -eq 0 ] || { echo "FAIL(T11): $FAILED rail probe(s) failed with keys present" >&2; exit 1; }
echo "PROOF: T11 rails — status table verified (10 rails + suno NOT-WIREABLE); LIVE=$LIVE DORMANT=$DORMANT FAIL=$FAILED"
exit 0
