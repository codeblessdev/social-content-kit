#!/usr/bin/env bash
# Clean and shape a phone-recorded voice: DeepFilterNet3 noise suppression, then EQ, compression and loudness.
# Usage: clean-voice.sh <input video/audio> <output.wav> [trim_start_s] [trim_end_s]
# See recorded-voice.md. Needs ffmpeg and uv; the first run downloads DeepFilterNet (ask the person first).
set -euo pipefail
IN="$1"; OUT="$2"; START="${3:-}"; END="${4:-}"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

ffmpeg -v error -y -i "$IN" -vn -ac 1 -ar 48000 "$TMP/raw.wav"
uvx --quiet --python 3.10 --index https://download.pytorch.org/whl/cpu --index-strategy unsafe-best-match \
  --with torch==2.0.1 --with torchaudio==2.0.2 --with "numpy<2" \
  --from deepfilternet deepFilter "$TMP/raw.wav" -o "$TMP/df" >/dev/null 2>&1

CHAIN="highpass=f=80,equalizer=f=170:t=q:w=0.9:g=3.5,equalizer=f=420:t=q:w=1.2:g=-2.5,equalizer=f=3000:t=q:w=0.9:g=3.5,equalizer=f=7000:t=q:w=1.5:g=-2,acompressor=threshold=-26dB:ratio=4:attack=5:release=90:makeup=6:knee=4,loudnorm=I=-13:TP=-1.2:LRA=6,alimiter=limit=0.89"
ffmpeg -v error -y -i "$TMP/df/raw_DeepFilterNet3.wav" -af "$CHAIN" -ar 48000 "$TMP/full.wav"

TRIM=()
[ -n "$START" ] && TRIM+=(-ss "$START")
[ -n "$END" ] && TRIM+=(-to "$END")
ffmpeg -v error -y "${TRIM[@]}" -i "$TMP/full.wav" -ac 2 "$OUT"
echo "✓ $OUT"
