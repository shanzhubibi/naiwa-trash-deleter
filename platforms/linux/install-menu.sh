#!/bin/sh
set -eu
cd "$(dirname "$0")"
ext="$HOME/.local/share/nautilus-python/extensions"
config="$HOME/.config/naiwa-trash-deleter"
mkdir -p "$ext" "$config"
printf '%s\n' "$PWD/naiwa.py" > "$config/launcher"
install -m 644 naiwa_menu.py "$ext/naiwa_menu.py"
printf '%s\n' '安装完成。请重启 GNOME「文件」（Nautilus），然后右键文件或文件夹 →「喂给奶蛙……」。'
