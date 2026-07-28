#!/bin/bash
# Sensory Engine setup — macOS (Apple Silicon), verified 2026-07.
# Idempotent: safe to run twice; every module checks before installing,
# re-downloads nothing that exists, and exits 0 on a healthy system.
#
# Structure: each install lane lives in setup.d/NN-name.sh and is sourced
# in order. Add capabilities by adding modules, not by editing this file.
set -uo pipefail
ENGINE="$HOME/sensory-engine"
FAILURES=0

echo "== Sensory Engine setup ($(date '+%Y-%m-%d %H:%M')) =="
for module in "$ENGINE"/setup.d/*.sh; do
  [ -e "$module" ] || continue
  echo ""
  echo "-- $(basename "$module")"
  if bash "$module"; then
    echo "-- OK: $(basename "$module")"
  else
    echo "-- FAILED: $(basename "$module")" >&2
    FAILURES=$((FAILURES+1))
  fi
done

echo ""
if [ "$FAILURES" -eq 0 ]; then
  echo "== setup complete: all modules OK =="
else
  echo "== setup finished with $FAILURES failed module(s) ==" >&2
  exit 1
fi
