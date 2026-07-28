#!/bin/bash
# 25-vtracer313.sh — vtracer sidecar venv on Python 3.13 (idempotent).
#
# WHY THIS EXISTS (verified 2026-07-26, macOS 26.2 arm64):
#  - vtracer's PyO3 wheel SEGFAULTS on CPython 3.14 (pointer-auth failure in
#    pyo3 extract_arguments_fastcall) on every call — import succeeds, calls crash.
#  - brew python@3.13's pip cannot bootstrap on macOS 26.2: its pyexpat wants
#    _XML_SetAllocTrackerActivationThreshold, missing from /usr/lib/libexpat.1.dylib.
#    Workaround: NEVER run pip under 3.13 — cross-install the cp313 wheel using
#    the main 3.14 venv's pip with --python-version 3.13 --target.
set -u
ENGINE="$HOME/sensory-engine"
V313="$ENGINE/.venv313"
MAIN_PIP="$ENGINE/.venv/bin/pip"

# Fast path: functional health check (import alone is NOT enough — the 3.14
# failure mode was import-OK/call-crash, so we verify an actual conversion).
if [ -x "$V313/bin/python" ] && "$V313/bin/python" - <<'PYEOF' >/dev/null 2>&1
import os, tempfile, vtracer
d = tempfile.mkdtemp()
src = os.path.join(d, "t.ppm")
with open(src, "wb") as f:  # 2x2 red PPM, no imagemagick needed
    f.write(b"P6\n2 2\n255\n" + b"\xff\x00\x00" * 4)
vtracer.convert_image_to_svg_py(src, os.path.join(d, "t.svg"), colormode="color")
PYEOF
then
  echo "[25-vtracer313] healthy (functional conversion OK)"
  exit 0
fi

# 1. python@3.13 via brew
if ! [ -x /opt/homebrew/bin/python3.13 ]; then
  echo "[25-vtracer313] installing python@3.13"
  for i in 1 2 3; do brew install python@3.13 && break; sleep 30; done
fi
[ -x /opt/homebrew/bin/python3.13 ] || { echo "[25-vtracer313] python3.13 missing" >&2; exit 1; }

# 2. bare venv (--without-pip: ensurepip is broken under 3.13 on this OS)
if [ ! -x "$V313/bin/python" ]; then
  /opt/homebrew/bin/python3.13 -m venv --without-pip "$V313" || exit 1
fi

# 3. cross-install the cp313 wheel from the healthy 3.14 pip
"$MAIN_PIP" install --quiet --upgrade \
  --target "$V313/lib/python3.13/site-packages" \
  --python-version 3.13 --only-binary :all: vtracer || exit 1

# 4. re-run the functional check
"$V313/bin/python" -c "
import os, tempfile, vtracer
d = tempfile.mkdtemp(); src = os.path.join(d, 't.ppm')
open(src, 'wb').write(b'P6\n2 2\n255\n' + b'\xff\x00\x00' * 4)
vtracer.convert_image_to_svg_py(src, os.path.join(d, 't.svg'), colormode='color')
print('[25-vtracer313] OK (installed + functional)')" || exit 1
exit 0
