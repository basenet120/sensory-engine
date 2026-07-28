#!/bin/bash
# T05-see-sound — spectrogram-readable gap + buried hum, proven mechanically.
# Fixture: 10 s of 1 kHz tone with a TRUE 1.0 s gap at t=4 (concat 4s+1s sil+5s),
# plus a continuous 60 Hz hum under everything (including the gap) at ~-30 dB.
# Asserts: (a) highpass>=300 Hz copy shows the low-level window at 4.0-5.0 +/-0.3
# (highpass first or the hum masks the gap); (b) numpy FFT of the gap window shows
# a dominant peak at 60 Hz +/-3 Hz. Spectrogram PNG saved for human/model reading.
set -uo pipefail
. "$HOME/sensory-engine/audio/bin/env.sh"
OUT="${1:?usage: T05-see-sound.sh <outdir>}"
mkdir -p "$OUT"
cd "$OUT" || exit 1

RATE=16000

# --- synthesize: (4s 1kHz + 1s true silence + 5s 1kHz) mixed with 10s 60Hz hum ---
# tone at -6 dB peak; hum at -30 dB peak. amix normalize=0 keeps absolute levels.
ffmpeg -hide_banner -y -filter_complex "\
sine=f=1000:d=4:r=$RATE,volume=-6dB[a];\
anullsrc=r=$RATE:cl=mono,atrim=0:1[s];\
sine=f=1000:d=5:r=$RATE,volume=-6dB[b];\
[a][s][b]concat=n=3:v=0:a=1[tone];\
sine=f=60:d=10:r=$RATE,volume=-30dB[hum];\
[tone][hum]amix=inputs=2:duration=first:normalize=0[out]" \
  -map "[out]" -ar $RATE -ac 1 -c:a pcm_s16le mix.wav || exit 2
"$AUDIO/bin/verify_audio.sh" mix.wav 9 || exit 2

# --- spectrogram PNG (sox; height must be 2^n+1) ---
SPEC="$OUT/T05-spectrogram.png"
sox mix.wav -n spectrogram -o "$SPEC" -x 1024 -y 513 -z 90 || exit 3
[ -s "$SPEC" ] || { echo "FAIL: spectrogram PNG missing/empty"; exit 3; }

# --- (a) gap detection on a highpass copy (hum removed, else it masks the gap) ---
ffmpeg -hide_banner -y -i mix.wav -af "highpass=f=300,highpass=f=300" hp.wav || exit 4
SIL=$(ffmpeg -hide_banner -i hp.wav -af silencedetect=noise=-45dB:d=0.5 -f null - 2>&1 \
      | grep silencedetect)
echo "$SIL" > silencedetect.log
GAP=$(python3 - <<EOF
import re,sys
log=open("silencedetect.log").read()
starts=[float(x) for x in re.findall(r"silence_start:\s*([\d.]+)",log)]
ends=[float(x) for x in re.findall(r"silence_end:\s*([\d.]+)",log)]
for s in starts:
    for e in ends:
        if abs(s-4.0)<=0.3 and abs(e-5.0)<=0.3:
            print(f"{s:.3f}-{e:.3f}"); sys.exit(0)
print(f"no 4.0-5.0 window; starts={starts} ends={ends}",file=sys.stderr); sys.exit(1)
EOF
) || { echo "FAIL: highpassed silencedetect found no low-level window at 4.0-5.0 +/-0.3"; exit 4; }

# --- (b) FFT of the gap window: dominant peak must be 60 Hz +/-3 Hz ---
HUM=$("$VENV_AUDIO/bin/python" - <<'EOF'
import numpy as np, soundfile as sf, sys
y, sr = sf.read("mix.wav")
seg = y[int(4.1*sr):int(4.9*sr)]           # inside the true gap: hum only
seg = seg - seg.mean()
w = np.hanning(len(seg))
mag = np.abs(np.fft.rfft(seg*w))
freqs = np.fft.rfftfreq(len(seg), 1/sr)
peak = float(freqs[int(np.argmax(mag))])
top = mag.max(); rest = mag.copy()
rest[np.abs(freqs-peak) < 10] = 0          # dominance vs everything outside +/-10 Hz
dom_db = 20*np.log10(top/max(rest.max(),1e-12))
print(f"{peak:.2f}Hz dom+{dom_db:.1f}dB")
sys.exit(0 if abs(peak-60.0) <= 3.0 else 1)
EOF
) || { echo "FAIL: gap-window FFT dominant peak not at 60 Hz +/-3 Hz (got: $HUM)"; exit 5; }

echo "PROOF: T05 gap@${GAP}s found on highpassed copy (silencedetect -45dB); gap-window FFT peak ${HUM} (60Hz hum survives the gap); spectrogram=$SPEC"
exit 0
