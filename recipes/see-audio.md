# see-audio — transcription with faster-whisper (+ yt-dlp ingest shape)

## Purpose
Turn speech audio (wav/mp3/m4a/aiff, or video soundtracks) into timestamped text.

## Verified command (2026-07-26)
```python
# venv python ($HOME/sensory-engine/.venv/bin/python)
from faster_whisper import WhisperModel
model = WhisperModel("tiny", compute_type="int8")   # tiny model pre-cached, int8 = fast CPU
segments, info = model.transcribe("audio.wav")
for s in segments:
    print(f"[{s.start:.2f} -> {s.end:.2f}] {s.text.strip()}")
```
Proof on $ASSETS_TEST/fixture-speech.wav (6.1 s):
```
[0.00 -> 1.76] The Kingfisher dives at dawn.
[1.76 -> 4.40] This sentence proves the sensory engine can hear.
[4.40 -> 6.28] The Kingfisher returns at dusk.
```
Assertion `"kingfisher" in full_text.lower()` passed; detected lang=en p=1.00.

## Assertions
- Expected keyword present after `.lower()` (whisper capitalizes freely — "Kingfisher").
- Segments are non-empty and timestamps monotonically increase.

## Gotchas
- `segments` is a lazy generator — transcription happens as you iterate; consume it before timing or reusing.
- tiny/int8 is fast but sloppy on names/jargon; bump to "base" or "small" for accuracy (will download on first use — tiny is the only pre-cached model).
- faster-whisper decodes via its bundled ffmpeg bindings: wav/aiff/mp3/m4a/mp4 all feed in directly, no pre-conversion needed.
- word_timestamps=True available on transcribe() if word-level timing needed (slower).

## URL ingest — yt-dlp (command shape only; NOT network-verified in this environment)
```bash
# capped-720p video+audio muxed to mp4:
yt-dlp -f "bv*[height<=720]+ba" --merge-output-format mp4 -o "%(title)s.%(ext)s" URL
# audio-only for transcription:
yt-dlp -f "ba" -x --audio-format m4a -o "audio.%(ext)s" URL
```
Then feed the file to faster-whisper as above.
