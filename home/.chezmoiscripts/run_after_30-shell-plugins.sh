#!/bin/bash
set -euo pipefail
omz="$HOME/.oh-my-zsh"
clone() { git clone -q --depth 1 "https://github.com/$1.git" "$2" || { echo "WARNING: could not download $1"; return 1; }; }
# Cloning a plugin first would create the folder and block Oh My Zsh from ever being installed.
[ -f "$omz/oh-my-zsh.sh" ] || clone ohmyzsh/ohmyzsh "$omz" || exit 0
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    [ -d "$omz/custom/plugins/$plugin" ] || clone "zsh-users/$plugin" "$omz/custom/plugins/$plugin" || true
done
