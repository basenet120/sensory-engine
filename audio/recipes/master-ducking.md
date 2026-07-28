# master-ducking — voice-over-music sidechain ducking

Purpose: mix a voice track over a music bed with the music automatically
dipping under speech (sidechaincompress), without the amix level-drop and
truncation traps.

## Verified command (2026-07-27)

Bed: `fluidsynth -ni -F midi8.wav -r 48000 $SOUNDFONT $AUDIO_TEST/midi-cmajor.mid`
then `ffmpeg -stream_loop 2 -i midi8.wav -t 20 music20.wav` (20 s bed).
Voice: fixture-speech.wav delayed 5 s.

```bash
ffmpeg -hide_banner -y -i music20.wav -i voice.wav -filter_complex "\
[1:a]aresample=48000,adelay=5000:all=1,asplit=2[vk][vm];\
[vk]apad[vkp];[vm]apad[vmp];\
[0:a]volume=12dB[m];\
[m][vkp]sidechaincompress=threshold=0.05:ratio=8:attack=20:release=400[ducko];\
[ducko]asplit=2[duck][ducktap];\
[duck][vmp]amix=inputs=2:duration=first:normalize=0[mix]" \
-map "[mix]" duck-mix.wav -map "[ducktap]" duck-music-only.wav
```

`duck-music-only.wav` is the debug tap: the ducked-music branch alone, for
measuring duck depth. Drop the asplit/second map for production.

## Assertions (all measured)

- Mix duration 20.000 s (assert 20.0 +/- 0.2) — PASS; verify_audio rms=-27.6dB.
- Duck depth, measured on duck-music-only.wav with windowed astats
  (`ffmpeg -ss <t> -t 3 -i f.wav -af astats=measure_perchannel=none -f null -`):
  - before speech 1-4 s: -32.11 dB RMS; during speech 6-9 s: -40.94 dB RMS
    (8.83 dB apparent drop).
  - Honest same-window control: UN-ducked bed at 6-9 s is -34.37 dB (the
    looped MIDI decays), so ducking itself contributes
    -34.37 -> -40.94 = **6.57 dB** (assert >= 6 dB) — PASS.

## Gotchas (proven)

- **apad BOTH voice branches** (sidechain key AND mix copy) + `amix=
  duration=first:normalize=0`, else output truncates at voice end
  (~11 s instead of 20 s). Music branch is input one of amix, so
  duration=first = bed length.
- `amix` default normalize=1 halves levels — always `normalize=0`.
- `adelay=5000:all=1` — without `all=1` only channel 1 is delayed.
- sidechaincompress `threshold` is linear amplitude (0.05 ~= -26 dBFS key
  level), not dB. ratio=8:attack=20:release=400 is a musical duck.
- Beds with natural decay (MIDI, sparse music) make windowed before/after
  comparisons lie — always control against the un-ducked bed at the SAME
  window, via a `[ducktap]` asplit rendered to its own file.
- FluidR3 render is quiet (-44 dB RMS); gain the bed (volume=12dB here)
  before the sidechain or the duck barely engages at threshold=0.05.
- Loudnorm the final mix afterwards (master-loudnorm.md); this recipe stops
  at the mix.
