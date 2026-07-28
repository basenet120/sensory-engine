#!/bin/bash
# check-seedance.sh — best-effort probe of where Seedance versions are available.
# No keys needed (public pages). Sources are HTML and may 429/redesign — every
# probe is tolerant; treat output as a pointer, verify at the provider before use.
set -u
UA="Mozilla/5.0 (Macintosh) sensory-engine-check"

probe() { # probe <label> <url> <grep-pattern>
  local label="$1" url="$2" pat="$3" body
  body="$(curl -sL --max-time 20 -A "$UA" "$url" 2>/dev/null)"
  if [ -z "$body" ]; then
    echo "  $label: unreachable (rate-limited or down — try later)"
  elif echo "$body" | grep -qiE "$pat"; then
    echo "  $label: MENTIONS $(echo "$body" | grep -oiE "$pat" | sort -iu | head -5 | tr '\n' ' ')"
  else
    echo "  $label: no match (page may be JS-rendered — NOT proof of absence)"
  fi
}

status_of() { # status_of <label> <url> — landing pages are stronger signals
  local label="$1" url="$2" code
  code="$(curl -sL -o /dev/null -w '%{http_code}' --max-time 20 -A "$UA" "$url" 2>/dev/null)"
  echo "  $label: HTTP ${code:-fail} ($url)"
}

echo "== Seedance availability probe ($(date '+%Y-%m-%d %H:%M')) =="
echo "-- fal landing pages (strong signal; 200 = product page exists):"
status_of "fal seedance-2.0" "https://fal.ai/seedance-2.0"
status_of "fal seedance-2.5" "https://fal.ai/seedance-2.5"
status_of "fal seedance-3.0" "https://fal.ai/seedance-3.0"
echo "-- search pages (weak signal, JS-rendered):"
probe "fal search" "https://fal.ai/models?keywords=seedance" 'seedance[-/ ]?[23]\.?[05]?'
probe "replicate search" "https://replicate.com/search?query=seedance" 'seedance[-/ ]?[23]\.?[05]?'
echo "-- BytePlus ModelArk (direct; BYTEPLUS_API_KEY):"
probe "byteplus docs" "https://docs.byteplus.com/en/docs/ModelArk/model-list" 'seedance[a-z0-9._-]*'
echo ""
echo "Key status: FAL_KEY $(printenv FAL_KEY >/dev/null && echo PRESENT || echo absent) | BYTEPLUS_API_KEY $(printenv BYTEPLUS_API_KEY >/dev/null && echo PRESENT || echo absent)"
echo "Rails doc: ~/sensory-engine/RAILS.md (Seedance section). Model IDs drift — always list-models at runtime."
