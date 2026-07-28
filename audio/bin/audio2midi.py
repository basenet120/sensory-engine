#!/usr/bin/env python3
"""audio2midi.py — audio-to-MIDI transcription, two engines.

Engines:
  basicpitch  Spotify basic-pitch (POLYPHONIC — chords work). Runs in the
              Python 3.11 sidecar venv audio/.venv-basicpitch (basic-pitch has
              no 3.14 path); this script shells out to its CLI, so run this
              script from any venv that has mido. Default when the sidecar
              exists.
  pyin        librosa pyin f0 tracking (fmin~C2, fmax~C6) + onset
              segmentation: each inter-onset segment gets the median voiced
              f0 -> one note event -> mido MIDI out. MONOPHONIC only — chords
              collapse to one (wrong) f0. Zero extra venv; fallback default.

Neither engine handles drums/percussion (no f0). Octave errors possible on
reverb-heavy or harmonically rich sources; pitch class is far more reliable
than absolute octave.

Usage: audio2midi.py <in_audio> <out.mid> [--engine basicpitch|pyin]
                     [--bpm N] [--fmin HZ] [--fmax HZ]   (pyin-only opts)
"""
import argparse
import glob
import os
import shutil
import subprocess
import sys
import tempfile

from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo

TPB = 480
# Sidecar venv is hardcoded (not in env.sh) — basic-pitch needs Python 3.11.
VENV_BP = os.path.join(os.path.expanduser("~"), "sensory-engine", "audio",
                       ".venv-basicpitch")
BP_CLI = os.path.join(VENV_BP, "bin", "basic-pitch")


def midi_note_names(path):
    """note_on pitches from a MIDI file, in on-order (for the summary line)."""
    names = "C C# D D# E F F# G G# A A# B".split()
    out = []
    for msg in MidiFile(path):
        if msg.type == "note_on" and msg.velocity > 0:
            out.append(f"{names[msg.note % 12]}{msg.note // 12 - 1}")
    return out


def run_basicpitch(a):
    with tempfile.TemporaryDirectory() as td:
        r = subprocess.run([BP_CLI, td, a.infile],
                           capture_output=True, text=True)
        if r.returncode != 0:
            sys.exit(f"basic-pitch failed:\n{r.stderr}")
        mids = glob.glob(os.path.join(td, "*.mid"))
        if not mids:
            sys.exit("basic-pitch produced no .mid")
        shutil.move(mids[0], a.out)


def run_pyin(a):
    import librosa
    import numpy as np

    fmin = a.fmin if a.fmin else librosa.note_to_hz("C2")
    fmax = a.fmax if a.fmax else librosa.note_to_hz("C6")
    y, sr = librosa.load(a.infile, sr=22050, mono=True)
    hop = 256

    f0, voiced_flag, _ = librosa.pyin(
        y, fmin=fmin, fmax=fmax, sr=sr, hop_length=hop,
        frame_length=2048)
    times = librosa.times_like(f0, sr=sr, hop_length=hop)

    onsets = librosa.onset.onset_detect(
        y=y, sr=sr, hop_length=hop, units="time", backtrack=True)
    # segment boundaries: onsets + end of file (aubioonset-style t=0 leading
    # onset is normal; ensure we start at 0 anyway)
    bounds = list(onsets)
    if not bounds or bounds[0] > 0.05:
        bounds.insert(0, 0.0)
    bounds.append(times[-1])

    notes = []  # (start_s, end_s, midi_note)
    for s, e in zip(bounds[:-1], bounds[1:]):
        if e - s < a.min_dur:
            continue
        mask = (times >= s) & (times < e) & voiced_flag & ~np.isnan(f0)
        if mask.sum() < 3:
            continue
        hz = float(np.median(f0[mask]))
        note = int(round(librosa.hz_to_midi(hz)))
        # trim segment end to last voiced frame so trailing silence isn't held
        seg_t = times[mask]
        notes.append((s, min(e, seg_t[-1] + hop / sr), note))

    # merge consecutive identical notes with tiny gaps
    merged = []
    for n in notes:
        if merged and n[2] == merged[-1][2] and n[0] - merged[-1][1] < 0.05:
            merged[-1] = (merged[-1][0], n[1], n[2])
        else:
            merged.append(list(n))

    mid = MidiFile(ticks_per_beat=TPB)
    tr = MidiTrack()
    tr.append(MetaMessage("set_tempo", tempo=bpm2tempo(a.bpm), time=0))
    tr.append(Message("program_change", channel=0, program=0, time=0))
    s2t = lambda s: int(round(s * a.bpm / 60 * TPB))
    cursor = 0
    for s, e, note in merged:
        on, off = s2t(s), s2t(e)
        tr.append(Message("note_on", channel=0, note=note, velocity=80,
                          time=max(0, on - cursor)))
        tr.append(Message("note_off", channel=0, note=note, velocity=0,
                          time=max(1, off - on)))
        cursor = max(on, cursor) + max(1, off - on)
    tr.append(MetaMessage("end_of_track", time=0))
    mid.tracks.append(tr)
    mid.save(a.out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("infile")
    ap.add_argument("out")
    ap.add_argument("--engine", choices=["basicpitch", "pyin"], default=None,
                    help="default: basicpitch if its sidecar venv exists, "
                         "else pyin")
    ap.add_argument("--bpm", type=float, default=120.0,
                    help="pyin only (basic-pitch writes its own timing)")
    ap.add_argument("--fmin", type=float, default=None, help="pyin only (Hz)")
    ap.add_argument("--fmax", type=float, default=None, help="pyin only (Hz)")
    ap.add_argument("--min-dur", type=float, default=0.08,
                    help="pyin only: drop segments shorter than this (s)")
    a = ap.parse_args()

    engine = a.engine or ("basicpitch" if os.access(BP_CLI, os.X_OK)
                          else "pyin")
    if engine == "basicpitch" and not os.access(BP_CLI, os.X_OK):
        sys.exit(f"basicpitch engine requested but {BP_CLI} not found "
                 "(run setup.d/56-basicpitch.sh)")

    if engine == "basicpitch":
        run_basicpitch(a)
    else:
        run_pyin(a)

    names = midi_note_names(a.out)
    print(f"wrote {a.out} [{engine}]: {len(names)} notes: {' '.join(names)}")


if __name__ == "__main__":
    main()
