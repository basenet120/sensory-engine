# deliver-narrated-video — TTS narration over existing video, ducked, no video re-encode

Purpose: lay a TTS narration over a video's own soundtrack, auto-duck the bed
under the voice (sidechaincompress), and mux with the video stream copied bit-
for-bit (`-c:v copy`).

## Verified pipeline (all commands ran 2026-07-27)

1) Narration (piper):
```bash
source $HOME/sensory-engine/audio/bin/env.sh
echo "The sensory engine converts raw media into verified deliverables. Every output is checked before it ships." \
| piper --model $AUDIO/assets/models/piper/en_US-lessac-medium.onnx --output_file narration.wav
# -> 6.23 s, RMS -14.9 dB
```

2) Duck + mix + mux (the canonical pattern):
```bash
ffmpeg -y -v error -i fixture-30s.mp4 -i narration.wav -filter_complex "
[1:a]aresample=48000,adelay=3000|3000,asplit=2[keym][keyd];
[keym]apad[nar];
[keyd]apad[key];
[0:a][key]sidechaincompress=threshold=0.02:ratio=8:attack=20:release=400[ducked];
[ducked][nar]amix=inputs=2:duration=first:normalize=0[aout]
" -map 0:v -map "[aout]" -c:v copy -c:a aac_at -b:a 128k narrated-video.mp4
```

Key points (each one bites if omitted):
- `adelay=3000|3000` — ms per channel; narration starts at t=3 s.
- `asplit` the delayed voice: ONE copy feeds the sidechain KEY, ONE feeds the
  mix. Both copies get `apad` — a short voice as key ends early and the
  compressor releases/filter EOFs; apad on BOTH branches + `amix=duration=first`
  keeps full 30 s output (proven trap: without this the output truncates at
  voice end).
- `amix ... normalize=0` — default normalize=1 halves levels.
- `-c:v copy` — h264 stream untouched (no re-encode); only audio encoded
  (aac_at 128k).

## Assertions (verified values)
- format duration 30.016 s (spec 30.0±0.2) — PASS.
- streams: h264 video (codec unchanged), aac audio present — PASS.
- verify_audio.sh: dur=30.016 rms=-18.9 dB — PASS.
- Content: extract narration window and ASR:
  ```bash
  ffmpeg -y -ss 3 -to 9.5 -i narrated-video.mp4 -vn -ac 1 -ar 16000 nar-window.wav
  whisper-cli -m $AUDIO/assets/models/ggml-base.en.bin -f nar-window.wav -np -nt
  ```
  Recovered verbatim: "The sensory engine converts raw media into verified
  deliverables. Every output is checked before it ships." — PASS.
- Duck proof (render bed alone, drop the amix stage, measure astats RMS):
  bed during narration (3.5–8.5 s) = **-39.4 dB** vs original -21.1 dB
  (≈18 dB gain reduction); bed outside narration (15–25 s) = -21.077 dB vs
  original -21.077 dB (unity). Sidechain confirmed working.

## Gotchas
- astats "Overall" section is absent on mono; awk for `RMS level dB` directly.
- threshold=0.02 (linear) suits ~-15 dB RMS TTS; raise ratio/lower threshold
  for louder beds.
- aac_at is the quality AAC lane on this box (no libfdk).
- Output duration may exceed source by one AAC frame (~21 ms) — keep the
  ±0.2 s tolerance.

Artifacts: $AUDIO_TEST/out-deliver/{narration.wav,narrated-video.mp4,bed-ducked.wav,nar-window.wav}
