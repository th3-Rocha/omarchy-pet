#!/bin/bash
# Installs the pet's voices for the current user, without sudo: Piper (GPL-3.0, from PyPI) in a
# venv of its own, and one voice per language from huggingface.co/rhasspy/piper-voices.
# Usage: install-voice.sh [--yes] [en pt-BR es fr de it nl pl ru tr]...   (English when none is named)
# Remove everything with: rm -r ~/.local/share/omarchy-pet/voice
set -euo pipefail
declare -A voices=(
  [en]=en/en_US/norman [pt-BR]=pt/pt_BR/faber [es]=es/es_ES/davefx [fr]=fr/fr_FR/tom [de]=de/de_DE/thorsten
  [it]=it/it_IT/paola [nl]=nl/nl_NL/ronnie [pl]=pl/pl_PL/darkman [ru]=ru/ru_RU/dmitri [tr]=tr/tr_TR/dfki)
yes=false
[[ ${1:-} == --yes ]] && { yes=true; shift; }
(($#)) || set -- en
for language; do [[ -n ${voices[$language]:-} ]] || { echo "Unknown language: $language" >&2; exit 2; }; done

to=${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-pet/voice
echo "This downloads into $to:"
[[ -x $to/venv/bin/python ]] || echo "  Piper 1.9.3 and its libraries, from pypi.org (about 75 MB)"
for language; do echo "  the $language voice, from huggingface.co/rhasspy/piper-voices (about 63 MB)"; done
$yes || { read -rp "Go ahead? [y/N] " answer; [[ $answer == [yY]* ]] || exit 0; }

mkdir -p "$to"
if [[ ! -x $to/venv/bin/piper ]]; then
  uv venv --quiet --allow-existing --python /usr/bin/python3 "$to/venv"
  uv pip install --python "$to/venv/bin/python" "piper-tts==1.9.3"
fi
for language; do
  path=${voices[$language]}
  file=$(cut -d/ -f2 <<<"$path")-${path##*/}-medium.onnx
  for f in "$file.json" "$file"; do
    [[ -s $to/$f ]] && continue
    curl -fL --proto '=https' --progress-bar "https://huggingface.co/rhasspy/piper-voices/resolve/main/$path/medium/$f" -o "$to/$f.part"
    mv "$to/$f.part" "$to/$f"
  done
done
echo "Voice ready. Click the pet and talk."
