# speak-edge — cloud polish, unofficial, DRAFTS ONLY

Purpose: Microsoft neural voices via the unofficial edge-tts client. Best raw
voice polish at $0, but it rides an unofficial endpoint: no SLA, no ToS cover,
can break or be blocked any day. Never put it in a production pipeline or a
commercial deliverable; use for drafts, temp tracks, voice auditions.

## Verified command
```bash
source $HOME/sensory-engine/audio/bin/env.sh
edge-tts --voice en-US-AriaNeural \
  --text "Your sentence here." \
  --write-media out.mp3
$AUDIO/bin/verify_audio.sh out.mp3
```
- Output is MP3 (24 kHz mono); convert: `ffmpeg -i out.mp3 -ar 48000 -ac 1 out.wav`.
- Needs network; a few hundred ms connect latency per call.

## Voice list (324 voices, verified)
```bash
edge-tts --list-voices        # Name / Gender / ContentCategories / Personalities
```
House default: `en-US-AriaNeural`. Rate/pitch flags: see speak-ssml-notes.md.

## Measured speed (network, 2026-07)
8.40 s audio in 1.56 s wall = **5.4x realtime** (network-bound, varies).

## License / ledger
Unofficial reverse-engineered API — treat output as **commercial_ok=no**.
```
2026-07-27	/abs/path/out.mp3	edge-tts	en-US-AriaNeural	MS unofficial API - no SLA/ToS cover	no
```

## When to pick
- Quick polished-sounding draft or voice audition: edge.
- Anything shipped, sold, or automated on a schedule: piper or kokoro instead.
- narrate.py: `--engine edge` (drafts only; each chunk is a network call).

## Gotchas
- Endpoint failures mid-batch are real; narrate.py's chunk cache means a re-run
  resumes where it died.
- No SSML input, but --rate/--pitch/--volume flags cover the basics.
