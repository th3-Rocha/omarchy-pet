#!/bin/bash
# Installs the pet's voices for the current user, without sudo: Piper (GPL-3.0, from PyPI) in a
# venv of its own, and one voice per language from huggingface.co/rhasspy/piper-voices.
# Every download is pinned: piper.lock has the hashes of the packages, voices.lock the commit, the
# hash and the size of each voice. What doesn't match is deleted and never loaded.
# Usage: install-voice.sh [--yes] [en pt-BR es fr de it nl pl ru tr]...   (English when none is named)
# Remove everything with: rm -r ~/.local/share/omarchy-pet/voice
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
commit=$(sed -n 's/^commit //p' "$here/voices.lock")
known() { grep -q -- "^$1 .*/" "$here/voices.lock"; }
yes=false
[[ ${1:-} == --yes ]] && { yes=true; shift; }
(($#)) || set -- en
for language; do
  [[ $language =~ ^[a-zA-Z-]+$ ]] && known "$language" || { echo "Unknown language: $language" >&2; exit 2; }
done

to=${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-pet/voice
echo "This downloads into $to:"
[[ -x $to/venv/bin/piper ]] || echo "  Piper 1.9.3 and its libraries, from pypi.org (about 75 MB)"
for language; do echo "  the $language voice, from huggingface.co/rhasspy/piper-voices (about 63 MB)"; done
$yes || { read -rp "Go ahead? [y/N] " answer; [[ $answer == [yY]* ]] || exit 0; }

part=
trap '[[ -z $part ]] || rm -f "$part"' EXIT
mkdir -p "$to"

if [[ ! -x $to/venv/bin/piper ]]; then
  uv venv --quiet --allow-existing --python /usr/bin/python3 "$to/venv"
  # No file past 200 MB, no more than 15 minutes, only wheels, only these hashes.
  (ulimit -f 204800
   timeout 900 uv pip install --python "$to/venv/bin/python" --require-hashes --only-binary :all: -r "$here/piper.lock")
fi

matches() { [[ -f $1 && $(stat -c %s "$1") == "$3" ]] && sha256sum --status -c <<<"$2  $1"; }

for language; do
  while read -r _ path hash size; do
    file=$to/${path##*/}
    matches "$file" "$hash" "$size" && continue
    part=$(mktemp "$file.XXXXXX.part")
    # curl gives up on a file that says it is bigger, a stalled transfer, or after 15 minutes;
    # head stops one that is bigger than it said.
    curl -fL --proto '=https' --proto-redir '=https' --max-redirs 5 --connect-timeout 20 --speed-limit 2000 --speed-time 60 \
      --max-time 900 --max-filesize "$size" --progress-bar \
      "https://huggingface.co/rhasspy/piper-voices/resolve/$commit/$path" | head -c "$((size + 1))" >"$part" ||
      { echo "The download of ${path##*/} stopped. Nothing was installed from it." >&2; exit 1; }
    matches "$part" "$hash" "$size" || { echo "${path##*/} is not the file this version of the pet knows. Nothing was installed from it." >&2; exit 1; }
    chmod 644 "$part"
    mv "$part" "$file"
    part=
  done < <(grep -- "^$language .*\.json " "$here/voices.lock"; grep -- "^$language .*\.onnx " "$here/voices.lock")
done
echo "Voice ready. Click the pet and talk."
