#!/bin/bash
# 30-npm.sh — npm global CLIs for the Sensory Engine (idempotent)
# node/npm live at /opt/homebrew (npm root -g is user-writable; no sudo, no prefix change needed)
set -euo pipefail
export PATH="/opt/homebrew/bin:$PATH"

command -v npm >/dev/null || { echo "npm not found (brew node missing)"; exit 1; }

missing=()
# package -> binary name it ships
command -v sharp        >/dev/null || missing+=(sharp-cli)     # binary is "sharp"
command -v svgo         >/dev/null || missing+=(svgo)
command -v realfavicon  >/dev/null || missing+=(realfavicon)

if [ ${#missing[@]} -gt 0 ]; then
  echo "Installing: ${missing[*]}"
  npm install -g "${missing[@]}"
fi

# verify each actually runs
sharp --version >/dev/null
svgo --version >/dev/null
realfavicon --help >/dev/null
echo "30-npm.sh OK"
