# hear-classify — what kind of sound is this (PANNs AudioSet tagging)

Purpose: 527-class AudioSet tagging with panns-inference in $VENV_TORCH.

## Verified recipe
```python
# "$VENV_TORCH/bin/python"
import numpy as np, librosa
from panns_inference import AudioTagging, labels
at = AudioTagging(checkpoint_path=None, device="cpu")   # loads ~/panns_data/Cnn14_mAP=0.431.pth
y, _ = librosa.load(path, sr=32000, mono=True)          # PANNs expects 32 kHz
clip, embedding = at.inference(y[None, :])              # batch dim required
top3 = np.argsort(clip[0])[::-1][:3]
[(labels[i], float(clip[0][i])) for i in top3]
```

## Verified results (2026-07)
- piper-test.wav (TTS speech): **Speech 0.656, Speech synthesizer 0.543, Narration/monologue
  0.047** — it even detects the voice is synthetic.
- musicgen-warm.wav (1.9 s generated music): **Music 0.643, Throbbing 0.298, Hum 0.172**.

Scores are independent sigmoids, not a softmax: they don't sum to 1; >0.5 = confident,
0.1-0.5 = present-ish. The second return value is a 2048-d embedding usable for similarity.

## Gotchas (both proven)
- Assets are ALREADY CACHED in ~/panns_data (Cnn14_mAP=0.431.pth + class_labels_indices.csv).
  Do NOT trigger a re-download: panns shells out to `wget`, which is ABSENT on this Mac — a
  cold download crashes. If the cache is ever lost, fetch the checkpoint manually with curl to
  ~/panns_data/ before instantiating AudioTagging.
- device="cpu" is fine (~3 s per clip incl. model load after warmup).
- Feed float32 mono at 32 kHz; wrong rate silently degrades tags.
