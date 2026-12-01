#!/bin/sh
set -eu
cd "$(dirname "$0")"
ext="$HOME/.local/share/nautilus-python/extensions"
config="$HOME/.config/naiwa-trash-deleter"
mkdir -p "$ext" "$config"
printf '%s\n' "$PWD/naiwa.py" > "$config/launcher"
install -m 644 naiwa_menu.py "$ext/naiwa_menu.py"
printf '%s\n' 'Restart Nautilus to load the menu.'
