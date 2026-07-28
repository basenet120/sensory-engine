# music-midi — $0 commercial-safe music lane (mido → fluidsynth → loudnorm)

Purpose: original algorithmic compositions (chord pad + melody + optional bass,
GM instruments) at zero cost with a clean commercial license: own composition +
FluidR3_GM soundfont (MIT) => `commercial_ok yes`.

## Compose (mido)

```bash
source $HOME/sensory-engine/audio/bin/env.sh
"$VENV_AUDIO/bin/python" $AUDIO/bin/make-music.py out.mid \
  --bpm 100 --bars 8 --style chill        # styles: chill | upbeat | minimal
```

- Deterministic per `--seed` (default 7). 4/4, 480 TPB, proper `set_tempo` +
  `time_signature` meta on track 0.
- Styles: chill = I-vi-IV-V, warm pad + e-piano + fingered bass; upbeat =
  I-V-vi-IV, saw/square + synth bass; minimal = I-IV two-chord, pad+vibes, no bass.
- Nominal duration = `bars * 4 * 60 / bpm` seconds (8 bars @ 100 BPM = 19.2 s).

## Render (fluidsynth, headless)

```bash
fluidsynth -ni -F raw.wav "$SOUNDFONT" out.mid
```

## Master (trim + fades + two-pass loudnorm to -14 LUFS) — ALWAYS last before encode

```bash
DUR=19.2  # bars*4*60/bpm
# pass 1: measure
ffmpeg -y -i raw.wav -t $DUR -af "afade=t=in:d=0.05,afade=t=out:st=$(echo "$DUR-1"|bc):d=1,loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json" -f null -
# pass 2: plug measured_* values back, linear=true
ffmpeg -y -i raw.wav -t $DUR -af "afade=t=in:d=0.05,afade=t=out:st=18.2:d=1,loudnorm=I=-14:TP=-1.5:LRA=11:measured_I=-33.41:measured_TP=-20.38:measured_LRA=1.90:measured_thresh=-43.50:offset=-0.08:linear=true" -ar 48000 final.wav
```

## Verified assertions (2026-07-27)

- `verify_audio.sh final.wav 15` → `dur=19.200000s rms=-15.59dB`
- ebur128 Integrated: **-14.0 LUFS** (target -14, linear mode)
- librosa `feature.tempo` → **99.38 BPM** for a 100 BPM piece (within ±5)
- Duration exactly bars*4*60/bpm after `-t` trim (within ±10% requirement)

## Gotchas

- **fluidsynth pads the render**: 19.2 s of MIDI came out as **24.2 s** of WAV
  (reverb tail + trailing silence). Always `-t <nominal>` in the master step or
  duration assertions fail.
- Pad velocities kept low (52) and melody 66-92 so the raw mix has headroom;
  raw render measured -33.4 LUFS, loudnorm linear mode lifts it cleanly.
- librosa tempo returns an ndarray — `float(np.atleast_1d(t)[0])`.
- Ledger every reusable render: tool `make-music.py+fluidsynth+ffmpeg-loudnorm`,
  license `own-composition+FluidR3(MIT)`, commercial_ok `yes`.
