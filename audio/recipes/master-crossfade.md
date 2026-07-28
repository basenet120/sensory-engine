# master-crossfade — joining takes with acrossfade

Purpose: join N takes/segments with smooth crossfades instead of hard concat
clicks. N inputs need N-1 chained acrossfade instances; each d-second fade
overlaps, so total = sum(durations) - (N-1)*d.

## Verified command (2026-07-27)

Fixtures: three 3 s sox tones (440/550/660 Hz, `vol 0.4` for headroom).

```bash
ffmpeg -hide_banner -y -i a.wav -i b.wav -i c.wav -filter_complex \
  "[0:a][1:a]acrossfade=d=1[x1];[x1][2:a]acrossfade=d=1[out]" \
  -map "[out]" crossfaded.wav
```

## Assertions (measured)

- Output duration 7.000000 s = 3*3 - 2*1 (assert 7.0 +/- 0.3) — PASS.
- verify_audio: rms=-11.4dB, decodes clean.

## Gotchas (proven)

- acrossfade takes exactly TWO inputs — chain pairwise for N takes
  ([x1] feeds the next instance), never try inputs=3.
- All inputs must share sample rate/channel layout; aresample first if mixing
  piper (22.05k) with 48k beds.
- acrossfade needs finite-duration inputs (it must find the first input's
  end); it will not work on infinite lavfi sources without atrim/d=.
- Default curves are triangular (`tri`); `c1=exp:c2=exp` or `qsin` sound
  smoother on music — duration math is unchanged.
- For speech takes, d=0.15-0.3 is enough; d=1 is a music-style blend.
