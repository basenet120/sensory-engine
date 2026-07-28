#!/usr/bin/env python3
"""narrate.py — long-form TTS narration orchestrator (auditory engine).

Usage:
  narrate.py <text-file> <out.wav> [--engine piper|kokoro|edge] [--voice V]
             [--gap-ms 650] [--target-lufs -16] [--workdir DIR]

Pipeline:
  normalize text -> chunk (sentence groups within paragraphs, <=~500 chars)
  -> per-chunk synth into a content-hashed cache (resume-on-failure)
  -> concat with silences (gap-ms between paragraphs, gap/2 between groups)
  -> two-pass loudnorm to --target-lufs (LAST step) -> verify -> ledger row.

Run under the audio venv (env.sh puts .venv-audio/bin on PATH, so plain
`narrate.py ...` resolves the right python3 for the kokoro path).
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

AUDIO = Path(os.environ.get("AUDIO", Path.home() / "sensory-engine/audio"))
VERIFY = AUDIO / "bin/verify_audio.sh"
LEDGER = os.environ.get("AUDIO_LEDGER", str(AUDIO / "assets/generated/LEDGER.tsv"))
PIPER_MODEL_DIR = AUDIO / "assets/models/piper"
KOKORO_DIR = AUDIO / "assets/models/kokoro"
CANON_RATE = 48000  # chunk canonical format: 48k mono s16 (delivery rate)
MAX_CHUNK_CHARS = 500

# ---------------------------------------------------------------- text normalize

ONES = ("zero one two three four five six seven eight nine ten eleven twelve "
        "thirteen fourteen fifteen sixteen seventeen eighteen nineteen").split()
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def int_to_words(n: int) -> str:
    if n < 0:
        return "minus " + int_to_words(-n)
    if n < 20:
        return ONES[n]
    if n < 100:
        t, r = divmod(n, 10)
        return TENS[t] + ("-" + ONES[r] if r else "")
    if n < 1000:
        h, r = divmod(n, 100)
        return ONES[h] + " hundred" + (" " + int_to_words(r) if r else "")
    for div, name in ((10**9, "billion"), (10**6, "million"), (10**3, "thousand")):
        if n >= div:
            head, r = divmod(n, div)
            return int_to_words(head) + " " + name + (" " + int_to_words(r) if r else "")
    return str(n)


def year_to_words(y: int) -> str:
    """1900-1999 and 2010-2099 read as pairs; 2000-2009 read whole."""
    if 1900 <= y <= 1999 or 2010 <= y <= 2099:
        hi, lo = divmod(y, 100)
        if lo == 0:
            return int_to_words(hi) + " hundred"
        if lo < 10:
            return int_to_words(hi) + " oh " + ONES[lo]
        return int_to_words(hi) + " " + int_to_words(lo)
    return int_to_words(y)


ABBREV = {
    r"\bDr\.": "Doctor", r"\bMr\.": "Mister", r"\bMrs\.": "Missus",
    r"\bMs\.": "Miss", r"\bProf\.": "Professor", r"\bSt\.": "Saint",
    r"\be\.g\.": "for example", r"\bi\.e\.": "that is", r"\betc\.": "et cetera",
    r"\bvs\.": "versus", r"\bapprox\.": "approximately", r"\bNo\.\s*(?=\d)": "number ",
}


def normalize_text(text: str) -> str:
    # URLs -> domain readout ("https://www.example.com/x" -> "example dot com")
    def url_repl(m):
        host = re.sub(r"^www\.", "", m.group("host"))
        return " " + host.replace(".", " dot ").replace("-", " dash ") + " "
    text = re.sub(r"(?:https?://|www\.)(?P<host>[A-Za-z0-9.-]+)[^\s]*",
                  lambda m: url_repl(m), text)
    # abbreviations
    for pat, rep in ABBREV.items():
        text = re.sub(pat, rep, text)
    # strip thousands separators inside numbers: 1,234,567 -> 1234567
    text = re.sub(r"(?<=\d),(?=\d{3}\b)", "", text)
    # money: $12 / $12.50 / $3,000 / $1.5 million
    def money_repl(m):
        whole, frac, scale = m.group(1), m.group(2), m.group(3)
        n = int(whole)
        if scale:  # $1.5 million -> one point five million dollars
            w = int_to_words(n)
            if frac:
                w += " point " + " ".join(ONES[int(d)] for d in frac)
            return f"{w} {scale} dollars"
        if frac and len(frac) == 2:  # cents
            w = int_to_words(n) + (" dollar" if n == 1 else " dollars")
            c = int(frac)
            if c:
                w += " and " + int_to_words(c) + (" cent" if c == 1 else " cents")
            return w
        w = int_to_words(n)
        if frac:
            w += " point " + " ".join(ONES[int(d)] for d in frac)
        return w + (" dollar" if n == 1 and not frac else " dollars")
    text = re.sub(r"\$(\d+)(?:\.(\d+))?(?:\s*(million|billion|trillion|thousand))?\b",
                  money_repl, text)
    # percents: 42% -> forty-two percent, 3.5% -> three point five percent
    def pct_repl(m):
        whole = int_to_words(int(m.group(1)))
        if m.group(2):
            whole += " point " + " ".join(ONES[int(d)] for d in m.group(2))
        return whole + " percent"
    text = re.sub(r"(\d+)(?:\.(\d+))?\s*%", pct_repl, text)
    # ordinals: 3rd -> third-ish (simple common cases)
    ORD = {1: "first", 2: "second", 3: "third", 5: "fifth", 8: "eighth",
           9: "ninth", 12: "twelfth"}
    def ord_repl(m):
        n = int(m.group(1))
        if n in ORD:
            return ORD[n]
        w = int_to_words(n)
        for suf, rep in (("y", "ieth"), ("", "th")):
            if w.endswith(suf):
                return w[: len(w) - len(suf)] + rep
        return w + "th"
    text = re.sub(r"\b(\d+)(?:st|nd|rd|th)\b", ord_repl, text)
    # years: standalone 4-digit 1100-2099
    def year_repl(m):
        return year_to_words(int(m.group(0)))
    text = re.sub(r"\b(19\d{2}|20\d{2})\b", year_repl, text)
    # decimals: 3.14 -> three point one four
    def dec_repl(m):
        return (int_to_words(int(m.group(1))) + " point "
                + " ".join(ONES[int(d)] for d in m.group(2)))
    text = re.sub(r"\b(\d+)\.(\d+)\b", dec_repl, text)
    # remaining plain integers < 1e9
    def num_repl(m):
        n = int(m.group(0))
        return int_to_words(n) if n < 10**9 else m.group(0)
    text = re.sub(r"\b\d+\b", num_repl, text)
    # tidy whitespace (but keep paragraph breaks)
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r" +\n", "\n", text)
    return text.strip()


# ---------------------------------------------------------------- chunking

def split_sentences(par: str) -> list[str]:
    parts = re.split(r"(?<=[.!?])\s+", par.strip())
    return [p.strip() for p in parts if p.strip()]


def chunk_text(text: str) -> list[dict]:
    """Return [{'text': str, 'par': int}] — sentence groups <= MAX_CHUNK_CHARS."""
    chunks = []
    paragraphs = [p for p in re.split(r"\n\s*\n", text) if p.strip()]
    for pi, par in enumerate(paragraphs):
        par = re.sub(r"\s+", " ", par)
        group = ""
        for sent in split_sentences(par):
            # hard-split pathological sentences
            while len(sent) > MAX_CHUNK_CHARS:
                cut = sent.rfind(" ", 0, MAX_CHUNK_CHARS)
                cut = cut if cut > 0 else MAX_CHUNK_CHARS
                if group:
                    chunks.append({"text": group, "par": pi})
                    group = ""
                chunks.append({"text": sent[:cut].strip(), "par": pi})
                sent = sent[cut:].strip()
            if group and len(group) + 1 + len(sent) > MAX_CHUNK_CHARS:
                chunks.append({"text": group, "par": pi})
                group = sent
            else:
                group = (group + " " + sent).strip()
        if group:
            chunks.append({"text": group, "par": pi})
    return chunks


# ---------------------------------------------------------------- synth engines

_KOKORO = None


def synth_chunk(engine: str, voice: str, text: str, out_wav: Path, tmpdir: Path):
    """Synthesize one chunk to out_wav in canonical 48k mono s16 format."""
    raw = tmpdir / (out_wav.stem + ".raw.wav")
    if engine == "piper":
        model = voice if voice.endswith(".onnx") else str(PIPER_MODEL_DIR / f"{voice}.onnx")
        subprocess.run(["piper", "-m", model, "-f", str(raw)],
                       input=text.encode(), check=True, capture_output=True)
    elif engine == "kokoro":
        global _KOKORO
        if _KOKORO is None:
            from kokoro_onnx import Kokoro
            _KOKORO = Kokoro(str(KOKORO_DIR / "kokoro-v1.0.onnx"),
                             str(KOKORO_DIR / "voices-v1.0.bin"))
        import soundfile as sf
        samples, sr = _KOKORO.create(text, voice=voice, speed=1.0, lang="en-us")
        sf.write(str(raw), samples, sr)
    elif engine == "edge":
        mp3 = tmpdir / (out_wav.stem + ".mp3")
        subprocess.run(["edge-tts", "--voice", voice, "--text", text,
                        "--write-media", str(mp3)], check=True, capture_output=True)
        raw = mp3
    else:
        raise SystemExit(f"unknown engine {engine}")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(raw),
                    "-ar", str(CANON_RATE), "-ac", "1", "-c:a", "pcm_s16le",
                    str(out_wav)], check=True)
    verify(out_wav, 0.2)


def verify(path: Path, min_dur: float = 0.2):
    r = subprocess.run(["bash", str(VERIFY), str(path), str(min_dur)],
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"verify_audio FAILED for {path}: {r.stderr.strip()}")
    print(r.stdout.strip())


# ---------------------------------------------------------------- assembly

def make_silence(path: Path, ms: int):
    if not path.exists():
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "lavfi",
                        "-i", f"anullsrc=r={CANON_RATE}:cl=mono",
                        "-t", f"{ms/1000:.3f}", "-c:a", "pcm_s16le", str(path)],
                       check=True)


def two_pass_loudnorm(src: Path, dst: Path, target: float):
    ln = f"loudnorm=I={target}:TP=-1.5:LRA=11"
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(src), "-af",
                        ln + ":print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True)
    m = json.loads(r.stderr[r.stderr.rindex("{"):r.stderr.rindex("}") + 1])
    filt = (f"{ln}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:"
            f"measured_LRA={m['input_lra']}:measured_thresh={m['input_thresh']}:"
            f"offset={m['target_offset']}:linear=true")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(src), "-af", filt,
                    "-ar", str(CANON_RATE), "-c:a", "pcm_s16le", str(dst)], check=True)


def measure_lufs(path: Path) -> float:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(path), "-af",
                        "ebur128=framelog=quiet", "-f", "null", "-"],
                       capture_output=True, text=True)
    m = re.search(r"I:\s*(-?[\d.]+)\s*LUFS", r.stderr)
    return float(m.group(1)) if m else float("nan")


DEFAULT_VOICE = {"piper": "en_US-ljspeech-high", "kokoro": "af_sarah",
                 "edge": "en-US-AriaNeural"}
ENGINE_META = {  # tool, license, commercial_ok — for the ledger row
    "piper": ("piper-tts", "MIT model; dataset: public domain (LJSpeech)", "yes"),
    "kokoro": ("kokoro-onnx", "Apache-2.0", "yes"),
    "edge": ("edge-tts", "MS unofficial API - no SLA/ToS cover", "no"),
}


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("text_file")
    ap.add_argument("out_wav")
    ap.add_argument("--engine", choices=["piper", "kokoro", "edge"], default="piper")
    ap.add_argument("--voice", default=None)
    ap.add_argument("--gap-ms", type=int, default=650)
    ap.add_argument("--target-lufs", type=float, default=-16.0)
    ap.add_argument("--workdir", default=None)
    args = ap.parse_args()

    voice = args.voice or DEFAULT_VOICE[args.engine]
    out = Path(args.out_wav).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    workdir = Path(args.workdir) if args.workdir else out.parent / (out.stem + ".narrate-cache")
    workdir.mkdir(parents=True, exist_ok=True)

    raw_text = Path(args.text_file).read_text()
    norm = normalize_text(raw_text)
    leftover = re.findall(r"\d", norm)
    if leftover:
        print(f"WARNING: normalizer left {len(leftover)} digit(s) in text", file=sys.stderr)
    (workdir / "normalized.txt").write_text(norm)

    chunks = chunk_text(norm)
    if not chunks:
        raise SystemExit("no text to narrate")

    cached_hits = 0
    for c in chunks:
        h = hashlib.sha256(f"{args.engine}|{voice}|{c['text']}".encode()).hexdigest()[:16]
        c["wav"] = workdir / f"chunk-{h}.wav"
        if c["wav"].exists() and c["wav"].stat().st_size > 44:
            cached_hits += 1
        else:
            print(f"synth [{args.engine}/{voice}] {c['text'][:60]!r}...")
            synth_chunk(args.engine, voice, c["text"], c["wav"], workdir)

    # silences + concat list
    gap_par = workdir / f"sil-{args.gap_ms}.wav"
    gap_grp = workdir / f"sil-{args.gap_ms // 2}.wav"
    make_silence(gap_par, args.gap_ms)
    make_silence(gap_grp, args.gap_ms // 2)
    lines = []
    for i, c in enumerate(chunks):
        if i > 0:
            prev = chunks[i - 1]
            gap = gap_par if c["par"] != prev["par"] else gap_grp
            lines.append(f"file '{gap}'")
        lines.append(f"file '{c['wav']}'")
    concat_list = workdir / "concat.txt"
    concat_list.write_text("\n".join(lines) + "\n")

    joined = workdir / "joined.wav"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0",
                    "-i", str(concat_list), "-c", "copy", str(joined)], check=True)
    verify(joined, 0.5)

    # loudness normalization is ALWAYS the last step
    two_pass_loudnorm(joined, out, args.target_lufs)
    verify(out, 0.5)
    lufs = measure_lufs(out)

    dur = float(subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", str(out)], capture_output=True, text=True).stdout.strip())

    tool, lic, com = ENGINE_META[args.engine]
    from datetime import date
    with open(LEDGER, "a") as f:
        f.write(f"{date.today().isoformat()}\t{out}\t{tool}\t{voice}\t{lic}\t{com}\n")

    print(f"SUMMARY: chunks={len(chunks)} cached_hits={cached_hits} "
          f"synthesized={len(chunks) - cached_hits} duration={dur:.2f}s "
          f"final_lufs={lufs:.2f} out={out}")


if __name__ == "__main__":
    main()
