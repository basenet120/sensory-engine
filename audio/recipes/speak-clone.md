# speak-clone — zero-shot voice cloning (Chatterbox Turbo, MIT, watermarked)

Purpose: clone any voice from ~10 s of clean reference audio and speak new
text in it. Local, $0, MIT-licensed, output is Perth-watermarked by design.

## Environment — why its own venv
Chatterbox lives in `$AUDIO/.venv-chatterbox` (Python 3.13 uv venv), NOT in
.venv-audio, because it pins old `transformers` and needs `setuptools<81`
(its `perth` watermarker still imports `pkg_resources`, removed in
setuptools>=81). Those pins conflict with the main venv (transformers 5.x).
Always call it as `"$AUDIO/.venv-chatterbox/bin/python"`.

## Verified invocation (cloned piper-lessac, spoke a NEW sentence)
```python
# "$AUDIO/.venv-chatterbox/bin/python"
import torchaudio
from chatterbox.tts_turbo import ChatterboxTurboTTS
model = ChatterboxTurboTTS.from_pretrained(device="mps")   # ~10 s load (cached HF weights)
wav = model.generate(
    "Yesterday the harbor was calm, and the fishing boats returned early.",
    audio_prompt_path="clone-ref.wav",   # >5 s required; ~10 s ideal
    norm_loudness=False,                 # REQUIRED on MPS — see gotcha
)
torchaudio.save("clone.wav", wav.cpu(), model.sr)          # 24 kHz mono
```
Then `verify_audio.sh` + transcribe-back
(`ffmpeg -ar 16000 -ac 1` → `whisper-cli -m $AUDIO/assets/models/ggml-base.en.bin`).

Proof run 2026-07-27: reference = 10.5 s of piper en_US-lessac-medium;
new-sentence output 5.12 s, RMS -15.8 dB; whisper transcribe-back was
word-perfect ("Yesterday the harbor was calm and the fishing boats returned
early with a remarkable catch.").

## MPS float64 gotcha (proven)
`norm_loudness=True` (default) runs pyloudnorm, which returns float64;
MPS cannot host float64 tensors → `TypeError: Cannot convert a MPS Tensor to
float64`. Pass `norm_loudness=False` and loudnorm the OUTPUT with ffmpeg
instead (loudnorm is the last step anyway). CPU device does not hit this.

## Measured speed (M-series MPS, 2026-07)
- Cold first generate (compile/warmup): 23.4 s for 5.1 s audio (0.22x RT).
- Same-process warm: 0.55x RT (2nd call), **1.1x RT** by the 3rd. Batch many
  chunks in ONE process; per-process cold start eats short jobs. (The "~2x RT"
  figure from the warm fixture is best-case long-chunk throughput.)

## Emotion / paralinguistics
Turbo supports inline tags in the text: `[laugh]`, plus `exaggeration=` (0-1)
and `cfg_weight=` on generate() for intensity control.

## Watermark + license + ledger
MIT license, commercial use OK. Every output carries an inaudible Perth
watermark by design (loaded as "PerthNet (Implicit)") — disclose when it
matters; do not strip.
```
2026-07-27	/abs/path/clone.wav	chatterbox-turbo	zero-shot clone of <ref>	MIT (Perth-watermarked)	yes
```
Ethics: only clone voices you have rights to (own recordings, licensed VO,
synthetic references like the piper test above).

## Fallback, DOCUMENT-ONLY: XTTS-v2 (coqui-tts) — NOT installed
- Multilingual zero-shot cloning, ~2 GB weights, needs `COQUI_TOS_AGREED=1`.
- License: Coqui Public Model License (CPML) — **non-commercial only**.
- Do not install unless a non-commercial multilingual clone is truly needed;
  Chatterbox covers the English cloning lane with a clean MIT license.
