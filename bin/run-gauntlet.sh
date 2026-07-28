#!/bin/bash
# Sensory Engine acceptance gauntlet.
# Runs every test module in gauntlet.d/ (T01..T10). Exit codes per module:
#   0 = PASS, 77 = SKIP (key-gated rail absent — expected at $0), else FAIL.
# Tests 1-7 MUST pass with zero API keys. Emits a pass/fail table and
# assets/test/gauntlet/gauntlet-report.md. Idempotent: safe to re-run.
set -u
. "$HOME/sensory-engine/bin/env.sh"
bash "$HOME/sensory-engine/bin/smoke.sh" || { echo "smoke.sh failed — environment broken, aborting gauntlet" >&2; exit 1; }
ENGINE="$HOME/sensory-engine"
GOUT="$ENGINE/assets/test/gauntlet"
REPORT="$GOUT/gauntlet-report.md"
mkdir -p "$GOUT"

declare -a NAMES STATUSES NOTES
FAILED=0

echo "== Sensory Engine gauntlet ($(date '+%Y-%m-%d %H:%M')) =="
for t in "$ENGINE"/gauntlet.d/T*.sh; do
  [ -e "$t" ] || continue
  name="$(basename "$t" .sh)"
  outdir="$GOUT/$name"
  mkdir -p "$outdir"
  echo ""
  echo "-- $name"
  log="$outdir/log.txt"
  bash "$t" "$outdir" >"$log" 2>&1
  code=$?
  # last PROOF: line in the log is the one-line evidence for the table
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
  echo "# Gauntlet report — $(date '+%Y-%m-%d %H:%M')"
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
[ "$FAILED" -eq 0 ] && { echo "== GAUNTLET GREEN =="; exit 0; }
echo "== $FAILED test(s) FAILED ==" >&2
exit 1
