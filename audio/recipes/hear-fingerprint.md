# hear-fingerprint — chromaprint acoustic fingerprints (local) + AcoustID (dormant)

Purpose: content-based audio identity. Fingerprint generation is fully local and keyless.

## Verified recipe
```bash
fpcalc -json in.wav        # -> {"duration": ..., "fingerprint": "AQAA..."}
```
- Verified on the C-major render (10.8 s) and on musicgen material: stable base64-ish
  compressed fingerprint, JSON parseable.
- **Minimum length trap (proven)**: fpcalc on the raw 1.94 s musicgen-warm.wav returns
  `ERROR: Empty fingerprint` — chromaprint needs roughly >= 3-4 s of audio. Workaround used:
  `ffmpeg -stream_loop 3 -i musicgen-warm.wav musicgen-loop.wav` (7.76 s) -> fingerprint OK.
- `-length N` limits analysis window (default 120 s); `-raw` gives integer arrays for
  local comparison (popcount of XORed uint32s = similarity).

## AcoustID lookup (documented, DORMANT — key-gated)
With an ACOUSTID_API_KEY (free, acoustid.org):
```bash
curl "https://api.acoustid.org/v2/lookup?client=$ACOUSTID_API_KEY&meta=recordings&duration=<int>&fingerprint=<fp>"
```
No key present on this machine; do not call. Local fingerprinting (dedupe, "is this the same
take", cache keys) needs no network at all.
