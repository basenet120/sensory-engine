# music-sfx — sox synth UI/SFX cookbook ($0, commercial_ok yes)

Purpose: instant UI sounds synthesized from nothing with sox — no samples, no
licenses. All five below verified 2026-07-27 and saved to `$AUDIO_GEN/sfx/`.
Always `-b 16` and explicit `vol` headroom (sox synth clips at default volume).

## Click / tap (two-partial sine burst, 40 ms)
```bash
sox -n -b 16 -r 48000 click.wav synth 0.04 sine 880 sine 1320 remix 1,2 \
  fade q 0.002 0.04 0.03 vol 0.6
```
`synth` with two sine args makes 2 channels; `remix 1,2` mixes them to mono.
Proof: dur 0.040s, RMS -12.7 dB, sox stat rough freq 1120 Hz (between partials), peak 0.57.

## Success chime (rising two-note E5 -> B5)
```bash
sox -n -b 16 -r 48000 c1.wav synth 0.18 sine 659.25 fade q 0.005 0.18 0.12 vol 0.5
sox -n -b 16 -r 48000 c2.wav synth 0.35 sine 987.77 fade q 0.005 0.35 0.30 vol 0.5
sox c1.wav c2.wav chime.wav
```
Proof: dur 0.530s, RMS -11.3 dB, rough freq 879 Hz (between the notes), peak 0.50.

## Error buzz (low square + overdrive)
```bash
sox -n -b 16 -r 48000 error.wav synth 0.3 square 110 overdrive 12 \
  fade q 0.005 0.3 0.08 vol 0.35
```
vol 0.35 because overdrive adds gain. Proof: dur 0.300s, RMS -10.5 dB, peak 0.35.
Note: sox "rough frequency" reads ~988 Hz — that is harmonic energy from the
overdriven square, not the 110 Hz fundamental; expected.

## Notification (C5-E5-G5 triad arpeggio)
```bash
for f in n1:523.25 n2:659.25 n3:783.99; do
  sox -n -b 16 -r 48000 ${f%%:*}.wav synth 0.12 sine ${f##*:} fade q 0.004 0.12 0.08 vol 0.5
done
sox n1.wav n2.wav n3.wav notify.wav
```
Proof: dur 0.360s, RMS -10.9 dB; aubiopitch tail reads ~785 Hz = G5 (783.99). ✔

## Whoosh (filtered noise + upward pitch bend)
```bash
sox -n -b 16 -r 48000 whoosh.wav synth 1.0 whitenoise sinc 200-2500 \
  bend 0,1500,0.9 fade h 0.15 1.0 0.5 vol 0.5
```
sox has no time-varying filter; `bend 0,1500,0.9` (bend +1500 cents over 0.9 s)
on band-limited noise gives the sweep. Proof: dur 1.000s, RMS -26.0 dB, rough
freq 1843 Hz inside the swept band.

## Assertions / gotchas
- Gate every file: `verify_audio.sh <f> 0.03` + `sox <f> -n stat` (Maximum
  amplitude < 1.0 = no clip; Rough frequency in the expected band).
- fade type q (quarter-sine) for percussive attacks, h (half-sine) for swells.
- Concatenation is just `sox a.wav b.wav out.wav` (same rate/channels required).
- Ledger: tool `sox-synth`, license `own-synthesis`, commercial_ok `yes`.
