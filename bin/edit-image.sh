#!/bin/bash
# edit-image.sh — $0 local instructed image editing (InstructPix2Pix on MPS).
# usage: edit-image.sh "instruction" in.png out.png [steps]
#
# Model: timbrooks/instruct-pix2pix, fp16 variant (~2.6GB HF cache), Euler
# Ancestral scheduler, image_guidance_scale 1.5. Runs in the audio torch venv
# (.venv-torch) — the only venv with torch+diffusers. First run downloads to
# the HF cache (pre-cached by setup.d/57-edit-lane.sh); warm runs load in
# ~10-30s and infer 15 steps @512px in ~11-15s on this machine.
set -u -o pipefail

INSTR="${1:?usage: edit-image.sh \"instruction\" in.png out.png [steps]}"
IN="${2:?usage: edit-image.sh \"instruction\" in.png out.png [steps]}"
OUTP="${3:?usage: edit-image.sh \"instruction\" in.png out.png [steps]}"
STEPS="${4:-15}"
[ -f "$IN" ] || { echo "FAIL: input not found: $IN" >&2; exit 1; }

VENV_TORCH="$HOME/sensory-engine/audio/.venv-torch"
PY="$VENV_TORCH/bin/python"
[ -x "$PY" ] || { echo "FAIL: $VENV_TORCH missing (run setup.sh)" >&2; exit 1; }

# python https doctrine: CA wiring via certifi (python.org 3.14 has none).
SSL_CERT_FILE="$("$PY" -c 'import certifi; print(certifi.where())')"
export SSL_CERT_FILE

# offline doctrine: when the model is already cached, load straight from the
# snapshot dir — zero Hub calls (the fp16-variant-only cache trips hub's
# incomplete-snapshot guard if loaded by repo id offline). Falls back to the
# repo id (network download) when the cache is absent.
MODEL="timbrooks/instruct-pix2pix"
HFC="$HOME/.cache/huggingface/hub/models--timbrooks--instruct-pix2pix"
if [ -f "$HFC/refs/main" ]; then
  SNAP="$HFC/snapshots/$(cat "$HFC/refs/main")"
  [ -f "$SNAP/model_index.json" ] && MODEL="$SNAP"
fi

exec "$PY" - "$INSTR" "$IN" "$OUTP" "$STEPS" "$MODEL" <<'PY'
import sys, time
import torch
from PIL import Image
from diffusers import StableDiffusionInstructPix2PixPipeline, EulerAncestralDiscreteScheduler

instr, inp, outp, steps, model = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
device = "mps" if torch.backends.mps.is_available() else "cpu"

t0 = time.time()
pipe = StableDiffusionInstructPix2PixPipeline.from_pretrained(
    model, torch_dtype=torch.float16, variant="fp16", safety_checker=None)
pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
pipe = pipe.to(device)
print(f"[edit-image] load {time.time()-t0:.0f}s device={device}", file=sys.stderr)

img = Image.open(inp).convert("RGB")
w, h = img.size
# pipeline wants dims divisible by 8; cap long edge at 512 for speed/VRAM
scale = min(1.0, 512 / max(w, h))
img = img.resize((max(8, int(w*scale)//8*8), max(8, int(h*scale)//8*8)))

t0 = time.time()
out = pipe(instr, image=img, num_inference_steps=steps,
           image_guidance_scale=1.5, guidance_scale=7.0,
           generator=torch.Generator("cpu").manual_seed(7)).images[0]
print(f"[edit-image] infer {time.time()-t0:.0f}s steps={steps} size={img.size}", file=sys.stderr)
out.save(outp)
print(outp)
PY
