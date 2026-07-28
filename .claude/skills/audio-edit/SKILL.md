---
name: audio-edit
description: Production-grade audio processing at $0 — mastering to LUFS targets, podcast cleanup, ducking, denoising, silence surgery, time/pitch, stem separation. Use for any "clean up / mix / master / fix this audio" task.
---

# audio-edit — processing & mastering (all local, verified)

Source `. "$HOME/sensory-engine/audio/bin/env.sh"`. After EVERY generation:
`verify_audio.sh <file>` (never trust a silent-failure WAV). Loudness
normalization is ALWAYS the last step before encode.

| Task | Recipe (verified numbers inside) |
|---|---|
| Master to platform loudness | `master-loudnorm.md` — TWO-PASS only; -16 podcasts / -14 streaming / -23 EBU; `linear=true` silently falls back to dynamic when input_tp+gain > TP target — check `normalization_type` |
| Podcast voice cleanup | `master-podcast-chain.md` — highpass 80 → arnndn/afftdn → adeclick → speechnorm → loudnorm last |
| Duck music under voice | `master-ducking.md` — sidechaincompress; `apad` BOTH voice branches + `amix=duration=first:normalize=0` or output truncates; threshold is LINEAR amplitude; measure duck depth vs an un-ducked control tap |
| Denoise (rescue ladder) | `master-denoise.md` — measured ranking here: noisereduce ≈ arnndn (28.8dB) >> afftdn (needs nf at MEASURED floor) > sox noisered (destructive). arnndn eats fricatives on lightly-noisy speech — reserve for heavy noise |
| Cut dead air | `master-silence.md` — silencedetect maps; silenceremove keeps `stop_duration` per gap |
| Speed / pitch | `master-timepitch.md` — atempo small changes; `rubberband` CLI for quality (`--pitch` SEMITONES, `--tempo` ratio; no ffmpeg rubberband filter here) |
| Crossfade takes | `master-crossfade.md` — `acrossfade=d=1` pairwise, N takes → N−1 instances |
| Stems / karaoke | `$VENV_TORCH/bin/python -m demucs -d cpu --two-stems=vocals` — FASTER than realtime on this machine (20s ≈ 10s) |
| Effects chains | pedalboard in `$VENV_AUDIO` (Compressor/Limiter/Reverb, VST3 loading) |

Format canon: ASR input 16kHz mono; delivery 44.1/48k; sox always `-b 16`.
Encoders: `lame -V2` music / `-V4` voice; `aac_at` (Apple, clamps bitrate on mono);
`opusenc` only wins on 44.1/48k sources. Codec trust table: `audio/recipes/formats.md`.
