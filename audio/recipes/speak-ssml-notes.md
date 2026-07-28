# speak-ssml-notes — honest notes on prosody/style control at $0

Short version: there is no real SSML lane in this shop. Plan prosody with
text (punctuation, paragraph breaks, narrate.py gaps), not markup.

## Engine-by-engine
- **piper**: plain text only. SSML tags are spoken literally. Only knobs:
  punctuation, and `--length-scale` (1.2 = ~20% slower) on the CLI.
- **kokoro**: plain text only. Knobs: `speed=` and voice choice. No tags.
- **chatterbox**: plain text plus inline paralinguistic tags (`[laugh]`) and
  `exaggeration=`/`cfg_weight=` params — expressive, but not SSML.
- **edge-tts**: no SSML input accepted by the client, but CLI flags map to the
  underlying prosody controls:
  ```bash
  edge-tts --voice en-US-AriaNeural --rate=-10% --text "..." --write-media out.mp3
  # also: --pitch=+5Hz  --volume=-10%
  ```
  VERIFIED 2026-07-27: same sentence, --rate=-10% → 4.78 s vs 4.30 s default
  (~11% longer). Note the `=` syntax (`--rate=-10%`); a space breaks argparse
  on negative values.

## Silence / pacing
Inter-sentence and inter-paragraph pauses are assembled, not spoken:
narrate.py inserts real silence (gap-ms between paragraphs, half between
sentence groups). For one-offs: `ffmpeg -f lavfi -i anullsrc=r=48000:cl=mono -t 0.65`.

## Style control beyond this
True style/emotion direction ("read this like a sports announcer") at $0 is
limited to chatterbox's exaggeration knob. When a key is present, Gemini
Flash TTS accepts natural-language style instructions — that is the paid lane;
nothing local matches it today.
