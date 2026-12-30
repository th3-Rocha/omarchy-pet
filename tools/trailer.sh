#!/bin/bash
# Draws every scene of the trailer at once and puts them together: tools/trailer.sh [OUT.mp4]
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-drawing/trailer.mp4} work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
scenes=(appear talk eyes throwing monitors mask end)
export QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
for scene in "${scenes[@]}"; do qml6 tools/trailer.qml -- "$scene" "$work" 2>"$work/$scene.log" & done
wait
before=0 length=0
for scene in "${scenes[@]}"; do
  frames=$(find "$work" -name "$scene*.jpg" | wc -l)
  [[ $scene == mask ]] && before=$length
  length=$((length + frames))
  for f in "$work/$scene"*.jpg; do printf "file '%s'\nduration 0.0333333\n" "$f"; done
done >"$work/list"
at() { awk -v b="$before" -v w="bare $1" 'index($0, w) { print b / 30 + $NF; exit }' "$work/mask.log"; }
python3 tools/trailer-sound.py "$work/sound.wav" "$(awk "BEGIN { print $length / 30 }")" "$(at true)" "$(at false)"
ffmpeg -v error -y -f concat -safe 0 -i "$work/list" -i "$work/sound.wav" -r 30 -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p \
  -c:a aac -b:a 160k -movflags +faststart -shortest "$out"
echo "$out: $length frames, mask off from $(at true) to $(at false) s"
