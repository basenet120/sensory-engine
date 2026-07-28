#!/bin/bash
# T02-loudness — two-pass loudnorm to -16 LUFS on pink noise, verified by ebur128.
# Usage: bash T02-loudness.sh <outdir>
set -uo pipefail
OUT="${1:?usage: bash T02-loudness.sh <outdir>}"
mkdir -p "$OUT"
source "$HOME/sensory-engine/audio/bin/env.sh"

SRC="$OUT/t02-pink.wav"
NORM="$OUT/t02-norm.wav"

# 30 s pink noise with headroom. anoisesrc a= is PEAK amplitude (RMS = a/sqrt(3)).
# Fixture calibrated for LINEAR loudnorm (per master-loudnorm.md gotchas):
#  - two levels (15 s @ a=0.3 + 15 s @ a=0.15): steady noise has LRA=0.00 and
#    loudnorm refuses linear mode when measured_LRA == 0;
#  - alimiter pre-limit (limit=0.2 ~ -14 dBFS, level=false): raw pink crest is
#    ~14 dB over LUFS, so input_tp + (I - input_i) would exceed TP=-1 and force
#    the silent dynamic fallback. Pre-limiting keeps the linear gain TP-safe.
ffmpeg -hide_banner -y -filter_complex \
  "anoisesrc=c=pink:a=0.3:r=48000:d=15:seed=101[n1];\
anoisesrc=c=pink:a=0.15:r=48000:d=15:seed=202[n2];\
[n1][n2]concat=n=2:v=0:a=1,alimiter=limit=0.2:level=false[out]" \
  -map "[out]" -ac 1 -c:a pcm_s16le "$SRC" 2>"$OUT/t02-gen.log" \
  || { echo "FAIL: pink noise generation"; exit 2; }
"$AUDIO/bin/verify_audio.sh" "$SRC" 25 || { echo "FAIL: verify_audio on pink source"; exit 3; }

# Pass 1 — measure (JSON on stderr, per master-loudnorm.md)
ffmpeg -hide_banner -y -i "$SRC" \
  -af "loudnorm=I=-16:TP=-1.0:LRA=11:print_format=json" -f null - \
  > "$OUT/t02-pass1.log" 2>&1

read -r MI MTP MLRA MTH OFF <<<"$(python3 - "$OUT/t02-pass1.log" <<'PY'
import json,sys,re
raw=open(sys.argv[1]).read()
blocks=re.findall(r"\{[^{}]*\}", raw, re.S)
j=json.loads(blocks[-1])
print(j["input_i"], j["input_tp"], j["input_lra"], j["input_thresh"], j["target_offset"])
PY
)"
[ -n "${MI:-}" ] && [ -n "${OFF:-}" ] || { echo "FAIL: could not parse pass-1 loudnorm JSON"; exit 4; }

# Pass 2 — apply measured values, request linear, pin output rate
ffmpeg -hide_banner -y -i "$SRC" \
  -af "loudnorm=I=-16:TP=-1.0:LRA=11:measured_I=${MI}:measured_TP=${MTP}:measured_LRA=${MLRA}:measured_thresh=${MTH}:offset=${OFF}:linear=true:print_format=json" \
  -ar 48000 "$NORM" > "$OUT/t02-pass2.log" 2>&1
[ -s "$NORM" ] || { echo "FAIL: pass-2 loudnorm produced no output"; exit 5; }

NTYPE=$(python3 - "$OUT/t02-pass2.log" <<'PY'
import json,sys,re
raw=open(sys.argv[1]).read()
blocks=re.findall(r"\{[^{}]*\}", raw, re.S)
print(json.loads(blocks[-1]).get("normalization_type","unknown") if blocks else "unknown")
PY
)

"$AUDIO/bin/verify_audio.sh" "$NORM" 25 || { echo "FAIL: verify_audio on normalized output"; exit 6; }
# --pixels-per-second 30 so all 30 s fit in 900 px (default zoom shows only ~4.8 s)
audiowaveform -i "$NORM" -o "$OUT/t02-waveform.png" -w 900 -h 200 \
  --pixels-per-second 30 --amplitude-scale auto >/dev/null 2>&1 || true

# Re-measure with ebur128 (independent of loudnorm's own report)
ffmpeg -hide_banner -i "$NORM" -af ebur128=peak=true -f null - 2>&1 | tail -30 > "$OUT/t02-ebur128.txt"
I=$(awk '/Integrated loudness/{f=1} f && /^ +I:/{print $2; exit}' "$OUT/t02-ebur128.txt")
TP=$(awk '/True peak/{f=1} f && /Peak:/{print $2; exit}' "$OUT/t02-ebur128.txt")
[ -n "$I" ] && [ -n "$TP" ] || { echo "FAIL: could not parse ebur128 summary"; exit 7; }

python3 -c "
import sys
i, tp = float('$I'), float('$TP')
assert -17.0 <= i <= -15.0, f'FAIL: integrated {i} LUFS outside [-17,-15]'
assert tp <= -1.0, f'FAIL: true peak {tp} dBTP > -1.0'
" || { echo "FAIL: I=$I LUFS TP=$TP dBTP (need I in [-17,-15], TP <= -1.0)"; exit 8; }

echo "PROOF: two-pass loudnorm (input_i=${MI}) -> I=${I} LUFS, TP=${TP} dBTP, normalization_type=${NTYPE} ($NORM)"
exit 0
