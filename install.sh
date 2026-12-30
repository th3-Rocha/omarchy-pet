#!/bin/bash
# Copies the plugin into Omarchy and puts the smiley on the bar. No sudo.
set -euo pipefail
cd "$(dirname "$0")"
to=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/rocha.pet
mkdir -p "$to"
rsync -a --delete --exclude __pycache__ --exclude /.git --exclude /.gitignore --exclude /drawing --exclude "/preview.*" --exclude /tests --exclude /tools --exclude /install.sh ./ "$to/"
omarchy plugin validate "$to"
omarchy-shell shell reloadPlugins >/dev/null
sleep 1
omarchy bar put rocha.pet --section right
echo "Installed. If the pet looks like the old one: omarchy restart shell"
