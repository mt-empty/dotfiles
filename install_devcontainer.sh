#!/bin/sh
# Sets up a dev container without asking anything. VS Code and the "dotfiles" dev container
# feature both call this file by name, sometimes one after the other, so it must be safe to run twice.
set -eu
dir="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
PATH="$HOME/.local/bin:$PATH"
if ! command -v chezmoi >/dev/null; then
    echo ">>> Installing chezmoi..."
    installer="$(curl -fsSL https://get.chezmoi.io)"
    sh -c "$installer" -- -b "$HOME/.local/bin"
fi
export DOTFILES_CONTAINER=1
exec chezmoi init --apply --force --no-tty --promptDefaults --source="$dir"
