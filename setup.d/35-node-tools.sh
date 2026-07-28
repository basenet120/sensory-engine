#!/bin/bash
# 35-node-tools.sh — engine-owned local npm tree (node-tools/) with pinned
# transitive deps. Currently: realfavicon with svgdom pinned to 0.1.19
# (newer svgdom's spec-strict serializer throws "Invalid State Error" inside
# realfavicon on any Node version). Wrapper: bin/realfavicon-fixed.
# SHARP_IGNORE_GLOBAL_LIBVIPS=1 is required: this machine has brew libvips,
# which makes sharp's installer attempt a source build (fails: node-addon-api).
set -euo pipefail
export PATH="/opt/homebrew/bin:$PATH"

command -v npm >/dev/null || { echo "npm not found (brew node missing)"; exit 1; }

NT="$HOME/sensory-engine/node-tools"
[ -f "$NT/package.json" ] || { echo "node-tools/package.json missing"; exit 1; }

if [ ! -x "$NT/node_modules/.bin/realfavicon" ]; then
  echo "Installing node-tools deps"
  (cd "$NT" && SHARP_IGNORE_GLOBAL_LIBVIPS=1 npm install)
fi

# verify: wrapper runs and the svgdom pin actually held
"$HOME/sensory-engine/bin/realfavicon-fixed" --help >/dev/null
node -e "
const v = require('$NT/node_modules/svgdom/package.json').version;
if (v !== '0.1.19') { console.error('svgdom pin lost: ' + v); process.exit(1); }
"
echo "35-node-tools.sh OK"
