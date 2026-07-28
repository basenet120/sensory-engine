#!/usr/bin/env python
"""whisper_to_srt.py <in.audio> <out_base> [--words] [--model SIZE]

Transcribes with faster-whisper (CPU int8, VAD on) and writes out_base.srt AND out_base.vtt.
--words enables word timestamps and splits any cue longer than MAX_CUE_S seconds at word
boundaries (without --words, long segments are kept whole).
"""
import argparse
import sys

MAX_CUE_S = 7.0


def ts_srt(t):
    ms = int(round(t * 1000))
    h, ms = divmod(ms, 3600000)
    m, ms = divmod(ms, 60000)
    s, ms = divmod(ms, 1000)
    return f"{h:02d}:{m:02d}:{s:02d},{ms:03d}"


def ts_vtt(t):
    return ts_srt(t).replace(",", ".")


def split_segment(seg):
    """Yield (start, end, text) cues, splitting at word boundaries if > MAX_CUE_S."""
    words = getattr(seg, "words", None)
    dur = seg.end - seg.start
    if not words or dur <= MAX_CUE_S:
        yield (seg.start, seg.end, seg.text.strip())
        return
    n_parts = int(dur // MAX_CUE_S) + 1
    target = dur / n_parts
    chunk, chunk_start = [], float(words[0].start)
    for w in words:
        chunk.append(w)
        if float(w.end) - chunk_start >= target and w is not words[-1]:
            yield (chunk_start, float(w.end), "".join(x.word for x in chunk).strip())
            chunk, chunk_start = [], float(w.end)
    if chunk:
        yield (chunk_start, float(chunk[-1].end), "".join(x.word for x in chunk).strip())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("infile")
    ap.add_argument("out_base")
    ap.add_argument("--words", action="store_true",
                    help="word timestamps; split cues >%.0fs at word boundaries" % MAX_CUE_S)
    ap.add_argument("--model", default="base")
    args = ap.parse_args()

    from faster_whisper import WhisperModel
    model = WhisperModel(args.model, device="cpu", compute_type="int8")
    segments, info = model.transcribe(args.infile, vad_filter=True,
                                      word_timestamps=args.words)
    segments = list(segments)  # lazy generator — materialize

    cues = []
    for seg in segments:
        for c in split_segment(seg):
            if c[2]:
                cues.append(c)
    if not cues:
        print("no speech found", file=sys.stderr)
        sys.exit(1)

    with open(args.out_base + ".srt", "w") as f:
        for i, (a, b, txt) in enumerate(cues, 1):
            f.write(f"{i}\n{ts_srt(a)} --> {ts_srt(b)}\n{txt}\n\n")

    with open(args.out_base + ".vtt", "w") as f:
        f.write("WEBVTT\n\n")
        for i, (a, b, txt) in enumerate(cues, 1):
            f.write(f"{i}\n{ts_vtt(a)} --> {ts_vtt(b)}\n{txt}\n\n")

    print(f"{args.out_base}.srt\n{args.out_base}.vtt  ({len(cues)} cues, lang={info.language})")


if __name__ == "__main__":
    main()
