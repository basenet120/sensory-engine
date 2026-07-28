# hear-diarize — who spoke when (pyannote 4.x) + speaker-attributed transcript

Purpose: speaker diarization with pyannote.audio 4.0.7 ($VENV_TORCH) and the merge with
faster-whisper segments into a "SPEAKER_00: text" transcript.

## Verified diarization recipe (NO token needed)
CRITICAL repo id: the ungated, locally-cached pipeline is
**`pyannote-community/speaker-diarization-community-1`** (org `pyannote-community`).
Plain `pyannote/speaker-diarization-community-1` is a GATED repo -> 401 GatedRepoError.
The community pipeline is already cached in ~/.cache/huggingface/hub — run with
`HF_HUB_OFFLINE=1` to guarantee no network.

```python
# HF_HUB_OFFLINE=1 "$VENV_TORCH/bin/python" ...
from pyannote.audio import Pipeline
pipe = Pipeline.from_pretrained("pyannote-community/speaker-diarization-community-1")
out = pipe(path)                                   # DiarizeOutput (pyannote 4.x API)
for turn, _, label in out.speaker_diarization.itertracks(yield_label=True):
    print(label, turn.start, turn.end)
```

Verified on $AUDIO_TEST/fixture-2speakers.wav (truth: Samantha 0-4.9 s, Daniel 5.5-11.3 s):
- SPEAKER_01: 0.03-4.86, SPEAKER_00: 5.53-11.34 — 2 speakers, boundaries within 70 ms of truth.
- Speaker labels are arbitrary per run (01 first here); never assume ordering.
- Benign UserWarning "std(): degrees of freedom <= 0" from pooling.py — ignore.
- Wall time ~15 s cold on the 11 s clip (model load dominates), CPU.

## Merge: whisper segments x diarization turns (midpoint containment)
For each whisper segment, take its midpoint (start+end)/2; assign the diarization turn that
contains that midpoint; fall back to nearest turn boundary if the midpoint lands in a gap
(happens: whisper and pyannote disagree by ~0.5 s around pauses). Then coalesce consecutive
same-speaker segments.

```python
mid = (s.start + s.end) / 2
spk = next((t for t in turns if t["start"] <= mid <= t["end"]), None) \
      or min(turns, key=lambda t: min(abs(mid-t["start"]), abs(mid-t["end"])))
```

Verified output on the fixture (two sentences -> two different speakers):
```
SPEAKER_01: The morning fog rolled slowly across the harbor while the fishing boats waited for the tide to turn.
SPEAKER_00: Deep beneath the old library the archivists catalogued forgotten manuscripts by candlelight every winter.
```
Assertion used: len(set(speakers)) == 2.

## Alternative (documented only — DO NOT install)
whisperx bundles ASR + alignment + pyannote diarization in one tool (`whisperx audio.wav
--diarize`). Not installed here; it pins its own torch/pyannote versions and would fight
$VENV_TORCH. Use the two-step recipe above instead.

## Gotchas
- pyannote 4.x changed the API: the pipeline returns a DiarizeOutput; the Annotation lives at
  `out.speaker_diarization` (3.x returned the Annotation directly).
- Run diarization in $VENV_TORCH, whisper merge in $VENV_AUDIO; pass turns between them as JSON.
- Midpoint containment beats overlap-maximization for short segments and is trivial to debug.
