# formats.md — the format canon (reference card)

All commands below were run and verified 2026-07-27 on this machine
(ffmpeg 8.1.2, LAME 4.0 64bits, sox 14.4.2, opusenc, aac_at, flac).

## The canon

| Stage | Format |
|---|---|
| ASR input | 16 kHz mono s16 wav (or flac) — Whisper's native rate; smaller uploads, faster decode, zero accuracy cost |
| Delivery | 44.1 kHz (music/CD lineage) or 48 kHz (video/broadcast) |
| sox output | ALWAYS `-b 16` (see below) |
| Loudness | loudnorm is ALWAYS the last step before encode |

## sox and `-b 16` (tested — honest result)

sox synth without `-b 16` emits **32-bit** PCM (`soxi -b` → 32).
Historical trap: LAME 3.x rejected 32-bit WAV. **Tested here: LAME 4.0
accepts it** — both file and `sox … -t wav - | lame -` pipe encoded 32-bit
input correctly (identical RMS -9.48 dB vs the 16-bit run, exit 0). So on
this box the hard failure does NOT reproduce.

`-b 16` stays IRON anyway:
- 2x smaller intermediates for identical audible content;
- portable to every 16-bit-only consumer (older lame, hardware, strict WAV
  parsers) — the trap returns the moment a file leaves this machine;
- with sox synth, pair with `vol`/gain headroom or 16-bit clips.

```bash
sox -n -b 16 out.wav synth 3 sine 440 vol 0.5   # canonical shape
```

## Encoder cheat-sheet (all verified on the same 10 s voice input, 16 kHz mono, 321,282 B wav)

| Use | Command | Size | Proof |
|---|---|---|---|
| Music mp3 | `lame -V2 in.wav out.mp3` | 76,608 B | dur=10.04 s rms=-20.90 dB |
| Voice mp3 | `lame -V4 in.wav out.mp3` | 68,832 B | dur=10.04 s rms=-20.90 dB |
| Voice opus | `opusenc --bitrate 96 in.wav out.opus` | 150,438 B | dur=10.04 s rms=-20.90 dB |
| AAC (quality lane) | `ffmpeg -i in.wav -c:a aac_at -b:a 128k out.m4a` | 62,845 B | dur=10.05 s rms=-20.94 dB |
| Lossless | `flac -f -o out.flac in.wav` | 208,677 B | bit-exact, rms=-20.89 dB |
| AAC (fdkaac CLI) | `fdkaac -b 128000 -o out.m4a in.wav` | 76,623 B | dur=6.27 s rms=-20.94 dB (6.13 s fixture-speech.wav) |
| HE-AAC (low-bitrate) | `fdkaac -p 5 -b 48000 -o out.m4a in.wav` | 40,354 B | dur=6.53 s rms=-21.21 dB (same fixture) |

Notes:
- opus looks oversized here only because opusenc resamples 16 kHz input to
  48 kHz internally; on real 44.1/48 kHz sources 96k opus beats mp3 for voice.
- aac_at is Apple's encoder — the quality AAC lane (no libfdk needed).
- fdkaac (brew formula **fdk-aac-encoder**, v1.0.8, Zlib-licensed frontend) is
  the standalone Fraunhofer CLI — its unique value is HE-AAC (`-p 5`) and
  HE-AAC v2 (`-p 29`) for very-low-bitrate voice; **aac_at remains canon** for
  plain AAC-LC. Verified 2026-07-27: encode + verify_audio.sh + faster-whisper
  round-trip recovered "kingfisher" from the decoded output. Bitrate is in
  bits/s (`-b 128000`, not `128k`); VBR via `-m 1..5`.
- Every generated file passed `verify_audio.sh` (existence, decode, duration,
  non-silence RMS).

## Loudness last (verified)

```bash
ffmpeg -y -i mixed.wav -af loudnorm=I=-16:TP=-1.5:LRA=11 -ar 48000 final.wav
# then encode final.wav with the cheat-sheet
```
Proof: 10 s voice input → ebur128 Integrated -16.4 LUFS (target -16).
Never normalize before edits/mixes — every later gain change invalidates it.

## Codec sanity matrix — trust-the-pipeline table (verified)

fixture-speech.wav (6.13 s, 16 kHz mono, 196,354 B; says "kingfisher" twice)
encoded at voice bitrates → decoded back to 16 kHz wav → faster-whisper
(base/int8/VAD):

| Codec | Encode | Size | Round-trip RMS | Words | "kingfisher" survives |
|---|---|---|---|---|---|
| mp3 | `lame -V4` | 42,192 B | -20.91 dB | 18 | yes (x2) |
| m4a | `aac_at 128k` | 39,177 B | -20.97 dB | 18 | yes (x2) |
| opus | `opusenc 96k` | 92,941 B | -20.92 dB | 18 | yes (x2) |
| flac | `flac` | 130,045 B | -20.90 dB | 18 | yes (x2) |

Conclusion: at voice bitrates every codec in the house is transparent to ASR.
Pick by delivery constraint, not by transcription fear.

## Gotchas
- aac_at pads duration slightly (6.13 s → 6.20 s encoder priming); harmless,
  but don't assert exact durations across an AAC round trip.
- flac warns `skipping unknown chunk 'LIST'` on WAVs with metadata chunks —
  cosmetic; add `--keep-foreign-metadata` only if the chunk matters.
- verify_audio.sh + a transcript check is the full acceptance gate for any
  new encode path.
