#!/bin/bash
# Auditory Engine acceptance gauntlet.
# Runs every test module in audio/gauntlet.d/ (T01..T11). Exit codes:
#   0 = PASS, 77 = SKIP (key-gated rail absent — expected at $0), else FAIL.
# T01-T10 MUST pass with zero API keys; T11 is vacuously green keyless.
set -u
. "$HOME/sensory-engine/audio/bin/env.sh"
bash "$HOME/sensory-engine/bin/smoke.sh" || { echo "smoke.sh failed — environment broken, aborting gauntlet" >&2; exit 1; }
GOUT="$AUDIO/assets/test/gauntlet"
REPORT="$GOUT/gauntlet-report.md"
mkdir -p "$GOUT"

declare -a NAMES STATUSES NOTES
FAILED=0

echo "== Auditory Engine gauntlet ($(date '+%Y-%m-%d %H:%M')) =="
for t in "$AUDIO"/gauntlet.d/T*.sh; do
  [ -e "$t" ] || continue
  name="$(basename "$t" .sh)"
  outdir="$GOUT/$name"
  mkdir -p "$outdir"
  echo ""
  echo "-- $name"
  log="$outdir/log.txt"
  bash "$t" "$outdir" >"$log" 2>&1
  code=$?
  note="$(grep '^PROOF:' "$log" | tail -1 | sed 's/^PROOF: //')"
  case $code in
    0)  status="PASS" ;;
    77) status="SKIP"; note="$(grep '^SKIP:' "$log" | tail -1 | sed 's/^SKIP: //')" ;;
    *)  status="FAIL"; FAILED=$((FAILED+1)); note="exit $code — see $log" ;;
  esac
  printf '   %-4s %s\n' "$status" "${note:-—}"
  NAMES+=("$name"); STATUSES+=("$status"); NOTES+=("${note:-—}")
done

{
  echo "# Auditory gauntlet report — $(date '+%Y-%m-%d %H:%M')"
  echo ""
  echo "| Test | Status | Evidence |"
  echo "|---|---|---|"
  for i in "${!NAMES[@]}"; do
    echo "| ${NAMES[$i]} | ${STATUSES[$i]} | ${NOTES[$i]//|/\\|} |"
  done
} > "$REPORT"

echo ""
echo "== report: $REPORT =="
column -t -s'|' "$REPORT" 2>/dev/null | sed 's/^ *//' | tail -n +4
[ "$FAILED" -eq 0 ] && { echo "== AUDITORY GAUNTLET GREEN =="; exit 0; }
echo "== $FAILED test(s) FAILED ==" >&2
exit 1
