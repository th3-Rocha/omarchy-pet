#!/bin/bash
# Installs the pet's voice for the current user, without sudo: Piper (GPL-3.0, from PyPI)
# in a venv of its own, and a Brazilian Portuguese voice from huggingface.co/rhasspy/piper-voices.
# About 140 MB. Remove it with: rm -r ~/.local/share/omarchy-pet/voice
# Usage: ./install-voice.sh [faber|cadu|jeff]
set -euo pipefail
name=${1:-faber}
[[ $name =~ ^(faber|cadu|jeff)$ ]] || { echo "Voices: faber, cadu, jeff" >&2; exit 2; }
to=${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-pet/voice
from=https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR/$name/medium
file=pt_BR-$name-medium.onnx
mkdir -p "$to"
[[ -x $to/venv/bin/python ]] || uv venv --quiet --python /usr/bin/python3 "$to/venv"
uv pip install --quiet --python "$to/venv/bin/python" "piper-tts==1.9.3"
for f in "$file.json" "$file"; do
  [[ -s $to/$f ]] || { curl -fL --proto '=https' --progress-bar "$from/$f" -o "$to/$f.part"; mv "$to/$f.part" "$to/$f"; }
done
echo "Voice ready: $to/$file"
