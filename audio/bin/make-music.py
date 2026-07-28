#!/usr/bin/env python3
"""make-music.py — $0 commercial-safe algorithmic music lane (own composition).

Composes a short piece with mido: chord pad + simple melody + optional bass,
General MIDI instruments, proper tempo meta. Render with fluidsynth + FluidR3
(MIT), master with ffmpeg loudnorm. Everything here is an original algorithmic
composition => commercial_ok yes.

Usage: make-music.py <out.mid> [--bpm N] [--bars N] [--style chill|upbeat|minimal] [--seed N]
"""
import argparse
import random

import mido
from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo

TPB = 480  # ticks per beat

# Diatonic chord progressions (scale degrees, 0-based) per style, in C major/A minor land.
STYLES = {
    # name: (progression degrees, pad program, melody program, bass program,
    #        melody density 0..1, use_bass)
    "chill":   ([0, 5, 3, 4], 89, 4, 33, 0.6, True),    # I vi IV V | pad warm, e-piano, fingered bass
    "upbeat":  ([0, 4, 5, 3], 81, 80, 38, 0.9, True),   # I V vi IV | saw lead + square, synth bass
    "minimal": ([0, 3], 91, 11, 0, 0.35, False),        # I IV      | pad choir, vibraphone, no bass
}

MAJOR = [0, 2, 4, 5, 7, 9, 11]


def triad(root_degree, base=60):
    """Diatonic triad on scale degree, around middle C."""
    return [base + MAJOR[(root_degree + i) % 7] + 12 * ((root_degree + i) // 7)
            for i in (0, 2, 4)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--bpm", type=int, default=100)
    ap.add_argument("--bars", type=int, default=8)
    ap.add_argument("--style", choices=STYLES, default="chill")
    ap.add_argument("--seed", type=int, default=7)
    a = ap.parse_args()
    rng = random.Random(a.seed)

    prog, pad_pgm, mel_pgm, bass_pgm, density, use_bass = STYLES[a.style]
    bar = 4 * TPB  # 4/4

    mid = MidiFile(ticks_per_beat=TPB)

    # --- meta / tempo track ---
    meta = MidiTrack()
    meta.append(MetaMessage("track_name", name=f"make-music {a.style}", time=0))
    meta.append(MetaMessage("set_tempo", tempo=bpm2tempo(a.bpm), time=0))
    meta.append(MetaMessage("time_signature", numerator=4, denominator=4, time=0))
    meta.append(MetaMessage("end_of_track", time=a.bars * bar))
    mid.tracks.append(meta)

    # --- chord pad, channel 0 ---
    pad = MidiTrack()
    pad.append(Message("program_change", channel=0, program=pad_pgm, time=0))
    for b in range(a.bars):
        notes = triad(prog[b % len(prog)])
        for i, n in enumerate(notes):
            pad.append(Message("note_on", channel=0, note=n, velocity=52,
                               time=0))
        pad.append(Message("note_off", channel=0, note=notes[0], velocity=0, time=bar))
        for n in notes[1:]:
            pad.append(Message("note_off", channel=0, note=n, velocity=0, time=0))
    pad.append(MetaMessage("end_of_track", time=0))
    mid.tracks.append(pad)

    # --- melody, channel 1: chord tones + passing tones, eighth-note grid ---
    mel = MidiTrack()
    mel.append(Message("program_change", channel=1, program=mel_pgm, time=0))
    gap = 0
    for b in range(a.bars):
        chord = triad(prog[b % len(prog)], base=72)  # octave up
        for step in range(8):  # eighth notes
            if rng.random() < density:
                if step % 2 == 0 or rng.random() < 0.4:
                    note = rng.choice(chord)
                else:  # passing tone from the scale near the chord root
                    note = 72 + MAJOR[rng.randrange(7)]
                vel = rng.randint(66, 92)
                mel.append(Message("note_on", channel=1, note=note, velocity=vel, time=gap))
                mel.append(Message("note_off", channel=1, note=note, velocity=0, time=TPB // 2))
                gap = 0
            else:
                gap += TPB // 2
    mel.append(MetaMessage("end_of_track", time=gap))
    mid.tracks.append(mel)

    # --- bass, channel 2: root notes on beats 1 and 3 ---
    if use_bass:
        bass = MidiTrack()
        bass.append(Message("program_change", channel=2, program=bass_pgm, time=0))
        for b in range(a.bars):
            root = triad(prog[b % len(prog)], base=36)[0]
            for _ in range(2):  # half notes
                bass.append(Message("note_on", channel=2, note=root, velocity=72, time=0))
                bass.append(Message("note_off", channel=2, note=root, velocity=0, time=2 * TPB))
        bass.append(MetaMessage("end_of_track", time=0))
        mid.tracks.append(bass)

    mid.save(a.out)
    beats = a.bars * 4
    print(f"wrote {a.out}: {a.style} {a.bars} bars @ {a.bpm} BPM "
          f"({beats * 60 / a.bpm:.1f}s, {len(mid.tracks)} tracks)")


if __name__ == "__main__":
    main()
