#!/bin/bash
# Sensory Engine capability audit — macOS edition.
# Reports what this machine can do RIGHT NOW: system, tools, ImageMagick
# generation+policy, browser, python env, API-key presence (never values),
# and downloaded model caches. Run before and after setup; diff = report.
. "$HOME/sensory-engine/bin/env.sh" 2>/dev/null || true

echo "=== SYSTEM ==="
echo "os: macOS $(sw_vers -productVersion) ($(uname -m))"
echo "cpu: $(sysctl -n hw.ncpu) cores"
echo "ram: $(( $(sysctl -n hw.memsize) / 1073741824 )) GB"
echo "disk_free: $(df -h "$HOME" | awk 'NR==2 {print $4}')"

echo ""
echo "=== TOOLS ==="
TOOLS="ffmpeg ffprobe magick convert vips vipsthumbnail exiftool gs rsvg-convert
tesseract pdftoppm mutool pandoc gifsicle qrencode pngquant jpegoptim potrace
oxipng cwebp avifenc heif-convert soffice weasyprint node npm python3 brew
fc-list say sharp svgo mozcjpeg rembg yt-dlp playwright scenedetect
vtracer-convert"
for t in $TOOLS; do
  p="$(command -v "$t" 2>/dev/null)"
  if [ -n "$p" ]; then
    printf '%-16s %s\n' "$t" "$p"
  else
    printf '%-16s MISSING\n' "$t"
  fi
done | sort -u
# soffice may only exist inside the app bundle
if ! command -v soffice >/dev/null 2>&1 && [ -x "/Applications/LibreOffice.app/Contents/MacOS/soffice" ]; then
  printf '%-16s %s (app bundle)\n' "soffice" "/Applications/LibreOffice.app/Contents/MacOS/soffice"
fi
# python-library organs (no CLI binary — probe by import)
for mod in faster_whisper docx pptx cv2 defusedxml; do
  if "$HOME/sensory-engine/.venv/bin/python" -c "import $mod" >/dev/null 2>&1; then
    printf '%-16s venv module\n' "$mod"
  else
    printf '%-16s MISSING (venv module)\n' "$mod"
  fi
done

echo ""
echo "=== IMAGEMAGICK ==="
if command -v magick >/dev/null 2>&1; then
  echo "generation: IM7 (binary: magick; legacy shims convert/identify exist)"
  echo "version: $(magick -version | head -1)"
elif command -v convert >/dev/null 2>&1; then
  echo "generation: IM6 (binary: convert)"
  echo "version: $(convert -version | head -1)"
else
  echo "generation: NONE"
fi
if command -v "${IM:-magick}" >/dev/null 2>&1; then
  if "${IM:-magick}" -list policy 2>/dev/null | grep -qi 'pattern: PDF'; then
    echo "pdf_policy: PDF pattern present in policy.xml — check rights"
  else
    echo "pdf_policy: unrestricted (no PDF block; prefer pdftoppm anyway)"
  fi
fi

echo ""
echo "=== BROWSER (for Playwright / screenshots) ==="
[ -d "/Applications/Google Chrome.app" ] && echo "chrome: installed (use channel='chrome', no browser download)" || echo "chrome: MISSING"
[ -d "/Applications/Firefox.app" ] && echo "firefox: installed"

echo ""
echo "=== PYTHON ==="
echo "python3: $(python3 --version 2>&1) ($(command -v python3))"
python3 -c "import sysconfig,os;p=os.path.join(sysconfig.get_path('stdlib'),'EXTERNALLY-MANAGED');print('pep668: externally-managed' if os.path.exists(p) else 'pep668: not externally-managed')"
if [ -d "$HOME/sensory-engine/.venv" ]; then
  echo "venv: $HOME/sensory-engine/.venv ($("$HOME/sensory-engine/.venv/bin/python" --version 2>&1))"
else
  echo "venv: not created yet"
fi

echo ""
echo "=== API KEYS (presence only) ==="
for k in GEMINI_API_KEY OPENAI_API_KEY FAL_KEY REPLICATE_API_TOKEN BFL_API_KEY \
         RUNWAYML_API_SECRET HF_TOKEN GROQ_API_KEY CLOUDFLARE_API_TOKEN \
         CLOUDFLARE_ACCOUNT_ID TOGETHER_API_KEY; do
  if printenv "$k" >/dev/null 2>&1; then echo "$k: PRESENT"; else echo "$k: absent"; fi
done

echo ""
echo "=== MODEL CACHES ==="
[ -d "$HOME/.u2net" ] && echo "rembg u2net: $(du -sh "$HOME/.u2net" 2>/dev/null | cut -f1)" || echo "rembg u2net: not downloaded"
FW_CACHE="$HOME/.cache/huggingface/hub"
if ls "$FW_CACHE" 2>/dev/null | grep -qi whisper; then
  echo "faster-whisper: $(ls "$FW_CACHE" | grep -i whisper | head -3 | tr '\n' ' ')"
else
  echo "faster-whisper: not downloaded"
fi

echo ""
echo "=== AUDIO ==="
# Pure reporter: tolerates anything missing (other lanes may be mid-install).
. "$HOME/sensory-engine/audio/bin/env.sh" 2>/dev/null || true
AUDIO="${AUDIO:-$HOME/sensory-engine/audio}"

echo "-- audio tools --"
for t in sox opusenc fluidsynth fpcalc aubioonset whisper-cli audiowaveform \
         rubberband lame flac uv; do
  p="$(command -v "$t" 2>/dev/null)"
  if [ -n "$p" ]; then printf '%-16s %s\n' "$t" "$p"; else printf '%-16s MISSING\n' "$t"; fi
done

echo "-- audio venvs --"
for v in "$AUDIO/.venv-audio" "$AUDIO/.venv-torch"; do
  if [ -x "$v/bin/python" ]; then
    echo "$(basename "$v"): $("$v/bin/python" --version 2>&1)"
  else
    echo "$(basename "$v"): MISSING"
  fi
done

echo "-- model assets --"
[ -s "${RNNN_MODEL:-$AUDIO/assets/models/sh.rnnn}" ] \
  && echo "rnnoise model: $(du -sh "${RNNN_MODEL:-$AUDIO/assets/models/sh.rnnn}" 2>/dev/null | cut -f1)" \
  || echo "rnnoise model: MISSING"
[ -s "${SOUNDFONT:-$AUDIO/assets/sf2/FluidR3_GM.sf2}" ] \
  && echo "soundfont FluidR3_GM: $(du -sh "${SOUNDFONT:-$AUDIO/assets/sf2/FluidR3_GM.sf2}" 2>/dev/null | cut -f1)" \
  || echo "soundfont FluidR3_GM: MISSING"
for pair in "piper:$HOME/.local/share/piper $AUDIO/assets/models/piper" \
            "kokoro:$AUDIO/assets/models/kokoro" \
            "whisper-ggml:$AUDIO/assets/models/ggml-base.en.bin" \
            "demucs:$HOME/.cache/huggingface/hub/models--adefossez--HTDemucs" \
            "panns:$HOME/panns_data $HOME/.cache/panns" \
            "musicgen:$HOME/.cache/huggingface/hub/models--facebook--musicgen-small"; do
  name="${pair%%:*}"; found=""
  for d in ${pair#*:}; do
    # models may be a directory OR a single file (e.g. the ggml .bin)
    [ -e "$d" ] && { found="$name: $(du -sh "$d" 2>/dev/null | cut -f1) ($d)"; break; }
  done
  echo "${found:-$name: MISSING}"
done

echo "-- audio API keys (presence only) --"
echo "(GEMINI/OPENAI/REPLICATE/HF/GROQ: see API KEYS section above — they also serve audio)"
for k in ELEVENLABS_API_KEY DEEPGRAM_API_KEY ASSEMBLYAI_API_KEY STABILITY_API_KEY \
         ACOUSTID_API_KEY FREESOUND_API_KEY; do
  if printenv "$k" >/dev/null 2>&1; then echo "$k: PRESENT"; else echo "$k: absent"; fi
done
