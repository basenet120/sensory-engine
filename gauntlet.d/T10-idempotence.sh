#!/bin/bash
# T10-idempotence — re-running setup.sh on a healthy system must be a fast
# no-op (exit 0, <120s, no re-downloads), and the capability audit must show
# the core toolchain fully present afterwards.
# usage: bash T10-idempotence.sh <outdir>
set -u -o pipefail
. "$HOME/sensory-engine/bin/env.sh"

OUT="${1:?usage: T10-idempotence.sh <outdir>}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"
fail() { echo "FAIL: $*" >&2; exit 1; }

# ---------------------------------------------------------------- setup re-run
SECONDS=0
bash "$HOME/sensory-engine/setup.sh" > "$OUT/setup-rerun.log" 2>&1
RC=$?
ELAPSED=$SECONDS
[ "$RC" -eq 0 ] || { tail -40 "$OUT/setup-rerun.log" >&2; fail "setup.sh re-run exited $RC (see setup-rerun.log)"; }
[ "$ELAPSED" -lt 120 ] || fail "setup.sh re-run took ${ELAPSED}s (>=120s suggests re-downloads; see setup-rerun.log)"
echo "[T10] setup.sh re-run: exit 0 in ${ELAPSED}s"

# ---------------------------------------------------------------- audit
bash "$HOME/sensory-engine/bin/capability-audit.sh" > "$OUT/audit-after.txt" 2> "$OUT/audit-stderr.txt"
ARC=$?
[ "$ARC" -eq 0 ] || { cat "$OUT/audit-stderr.txt" >&2; fail "capability-audit.sh exited $ARC"; }
[ -s "$OUT/audit-stderr.txt" ] && { echo "FAIL: capability-audit.sh wrote to stderr:" >&2; cat "$OUT/audit-stderr.txt" >&2; exit 1; }
echo "[T10] capability-audit.sh: exit 0, clean stderr"

# core set must have zero MISSING entries in the TOOLS section
CORE="ffmpeg magick vips exiftool gs tesseract pdftoppm soffice weasyprint rembg playwright"
TOOLS_SECTION="$OUT/tools-section.txt"
awk '/^=== TOOLS ===/{f=1;next} /^=== /{f=0} f' "$OUT/audit-after.txt" > "$TOOLS_SECTION"
[ -s "$TOOLS_SECTION" ] || fail "could not extract TOOLS section from audit-after.txt"
MISSING=""
for t in $CORE; do
  if grep -Eq "^${t}[[:space:]]+MISSING" "$TOOLS_SECTION"; then
    MISSING="$MISSING $t"
  elif ! grep -Eq "^${t}[[:space:]]+/" "$TOOLS_SECTION"; then
    MISSING="$MISSING $t(no-path-line)"
  fi
done
[ -z "$MISSING" ] || fail "core tools MISSING in audit:$MISSING"
echo "[T10] core toolchain present: $CORE"

echo "PROOF: setup.sh re-ran clean (exit 0, ${ELAPSED}s < 120s) and audit-after.txt shows zero MISSING core tools ($(echo "$CORE" | wc -w | tr -d ' ') checked)"
exit 0
