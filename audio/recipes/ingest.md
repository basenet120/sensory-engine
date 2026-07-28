# ingest.md — getting outside audio into the engine

Purpose: the ingestion lane. Any media file (local or yt-dlp-fetched) enters
through `asr.sh` for hearing, or through the 16 kHz post-step for any ASR tool.

## The universal hearing entrypoint (VERIFIED)

```bash
source ~/sensory-engine/audio/bin/env.sh
asr.sh <any-media-file> [outbase]     # on PATH via env.sh
```

- Accepts ANY audio/video file ffmpeg decodes (`-vn` drops video streams).
- Normalizes to ASR canon first: 16 kHz mono s16 wav. Why: Whisper is trained
  on 16 kHz mono and resamples internally anyway — pre-converting cuts decode
  time and shrinks API-upload payloads ~6x vs 48 kHz stereo, zero accuracy cost.
- Engine: faster-whisper base / int8 / `vad_filter=True` via $VENV_AUDIO.
- Writes `outbase.txt` `.srt` `.vtt` `.json` (segments + timestamps); prints
  language, duration, wall time, realtime factor.

Verified proofs (2026-07-27):
- `fixture-speech.wav` → 18 words, "kingfisher" intact, rtf=0.12x.
- `fixture-30s.mp4` (video in; audio is a pure sine) → **0 segments, 0 words**.
  That empty transcript IS the pass condition: `vad_filter=True` prevents
  Whisper hallucinating text on tones/music/silence. Never run ASR without it.
- `edge-test.mp3` (24 kHz mp3) → 10 words, rtf=0.15x.

## yt-dlp ingestion shapes (syntax-verified offline, no external downloads run)

yt-dlp 2026.07.04 lives in $VENV_AUDIO (`"$VENV_AUDIO/bin/yt-dlp" --version`
→ 2026.07.04). All shapes below were option-parse-checked by appending
`--version` (yt-dlp parses the full option set before acting — a free offline
syntax check).

```bash
YTDLP="$VENV_AUDIO/bin/yt-dlp"

# 1. Best-audio → wav (feeds asr.sh / DSP directly)
"$YTDLP" -f bestaudio -x --audio-format wav -o '%(title)s.%(ext)s' URL

# 2. Best-audio → mp3, best VBR quality
"$YTDLP" -f bestaudio -x --audio-format mp3 --audio-quality 0 URL

# 3. Playlist item selection (items 2-5) with index-prefixed names
"$YTDLP" -I 2:5 -f bestaudio -x --audio-format wav \
  -o '%(playlist_index)02d-%(title)s.%(ext)s' PLAYLIST_URL
```

Notes:
- `-x` requires ffmpeg (present, 8.1.2); `--audio-format wav` decodes — big
  files. Prefer keeping the native container (`-f bestaudio` alone, usually
  .webm/opus or .m4a) when only ASR is needed; asr.sh eats those directly.
- `-I` is `--playlist-items`; also accepts `1,3,7` and open ranges `4:`.

## The 16 kHz post-step (when not using asr.sh)

```bash
ffmpeg -y -i in.any -vn -ac 1 -ar 16000 -sample_fmt s16 asr-in.wav
```

This is the exact canon asr.sh applies internally. Any external ASR/API gets
this file, never the original.

## Gotchas
- faster-whisper `transcribe()` is a LAZY generator — `list()` it.
- Always `vad_filter=True` (see sine proof above).
- asr.sh defaults outbase to the input path minus extension — pass an explicit
  outbase to keep outputs out of asset directories.
- yt-dlp downloads of third-party media: check license before any ledgered
  reuse; ingested media is analysis input, not a redistributable asset.
