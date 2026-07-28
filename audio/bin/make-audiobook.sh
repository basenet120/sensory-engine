#!/bin/bash
# make-audiobook.sh <chapters-dir> <out.m4b>
# Concats every .wav in <chapters-dir> (sorted by name), builds an FFMETADATA1
# chapter map from the REAL per-file durations, and muxes to .m4b
# (aac_at 96k, -f mp4 EXPLICIT: ffmpeg does not infer mp4 from the .m4b ext).
# Chapter titles = file basenames (extension stripped).
set -euo pipefail
source "$HOME/sensory-engine/audio/bin/env.sh"

DIR="${1:?usage: make-audiobook.sh <chapters-dir> <out.m4b>}"
OUTM4B="${2:?out.m4b}"
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT

shopt -s nullglob
FILES=("$DIR"/*.wav)
[ ${#FILES[@]} -gt 0 ] || { echo "no .wav files in $DIR" >&2; exit 1; }

# concat list + FFMETADATA1 from real durations
: > "$WORK/list.txt"
{ echo ";FFMETADATA1"; } > "$WORK/meta.txt"
T0=0
for f in "${FILES[@]}"; do
  printf "file '%s'\n" "$f" >> "$WORK/list.txt"
  D=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$f")
  T1=$(python3 -c "print(int(round(($T0)+($D*1000))))")
  NAME=$(basename "${f%.*}")
  { echo "[CHAPTER]"; echo "TIMEBASE=1/1000"; echo "START=$T0"; echo "END=$T1";
    echo "title=$NAME"; } >> "$WORK/meta.txt"
  T0=$T1
done

ffmpeg -y -v error -f concat -safe 0 -i "$WORK/list.txt" "$WORK/concat.wav"
ffmpeg -y -v error -i "$WORK/concat.wav" -i "$WORK/meta.txt" -map_chapters 1 \
  -c:a aac_at -b:a 96k -f mp4 "$OUTM4B"

"$AUDIO/bin/verify_audio.sh" "$OUTM4B" 1
ffprobe -v error -show_chapters -of csv "$OUTM4B"
echo "PROOF: audiobook $OUTM4B (${#FILES[@]} chapters, ${T0} ms)"
