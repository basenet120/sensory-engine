---
name: audio-deliver
description: Package audio into finished deliverables — podcasts with chapters+RSS, audiobooks (m4b), narrated videos, captioned audiograms, waveform assets, decks and web embeds. Use when audio must ship inside a product, not just exist as a WAV.
---

# audio-deliver — audio → shipped deliverables

Source `. "$HOME/sensory-engine/audio/bin/env.sh"`.

| Deliverable | Command / recipe |
|---|---|
| Podcast episode | `bin/podcast-pack.sh voice.wav "Title" outdir/` — clean chain → −16 LUFS → mp3 → mutagen CHAP/CTOC (ffmpeg CANNOT write ID3 chapters — silently drops them; CTOC needs TOP_LEVEL\|ORDERED or Apple ignores CHAP) → eyeD3 tags/cover → feedgen RSS (`deliver-podcast.md`) |
| Audiobook | `bin/make-audiobook.sh chapters-dir/ out.m4b` — FFMETADATA chapters, `-f mp4` EXPLICIT (never inferred from .m4b), aac_at (`deliver-audiobook.md`) |
| Narrated video | `deliver-narrated-video.md` — TTS → adelay → duck original audio → mux `-map 0:v -c:v copy` (no re-encode) |
| Captions | `deliver-captions.md` — whisper→SRT/VTT; burn-in via magick-caption overlay (NO libass in this ffmpeg); `mov_text` sidecar for players; `.vtt` `<track>` for web (browsers ignore mov_text) |
| Audiogram | `bin/audiogram.sh audio cover.png out.mp4` — showwaves overlay, `-shortest -pix_fmt yuv420p` both mandatory (`deliver-audiogram.md`) |
| Waveform for wavesurfer.js | `audiowaveform` PNG + JSON peaks (`deliver-waveform-assets.md`) |
| Audio in decks | python-pptx has NO add_audio — `add_movie(mp3, mime_type='audio/mpeg', poster_frame_image=cover)`, ALWAYS set poster (`deliver-deck-web.md`) |
| Web embeds | mp3/m4a primary; opus optional `<source>` (Safari ≥18.4 only); aac_at clamps bitrate on mono — force stereo if nominal rate matters |

Iron rules: never assert exact durations across AAC (encoder padding);
`verify_audio.sh` after every render; round-trip visual outputs (extract a frame,
Read it) before claiming success. Acceptance: `audio/bin/run-gauntlet.sh`.
