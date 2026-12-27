#!/bin/bash
set -euo pipefail
clone() { [ -d "$2" ] || git clone -q --depth 1 "https://github.com/$1.git" "$2" || echo "WARNING: could not download $1"; }
clone ohmyzsh/ohmyzsh "$HOME/.oh-my-zsh"
clone zsh-users/zsh-autosuggestions "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
clone zsh-users/zsh-syntax-highlighting "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"
