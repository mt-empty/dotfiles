#!/bin/sh
# Sets up a dev container without asking anything. VS Code and the "dotfiles" dev container
# feature both call this file by name, sometimes one after the other, so it must be safe to run twice.
set -eu
if [ "${DOTFILES_CONTAINER-}" != 1 ] && [ ! -e /.dockerenv ] && [ ! -e /run/.containerenv ] && [ -z "${REMOTE_CONTAINERS-}${CODESPACES-}" ]; then
    echo "ERROR: this doesn't look like a container. Use install.sh, or set DOTFILES_CONTAINER=1 if it is one." >&2
    exit 1
fi
dir="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
PATH="$HOME/.local/bin:$PATH"
if ! command -v chezmoi >/dev/null; then
    echo ">>> Installing chezmoi..."
    installer="$(curl -fsSL https://get.chezmoi.io)"
    sh -c "$installer" -- -b "$HOME/.local/bin"
fi
export PATH DOTFILES_CONTAINER=1
chezmoi init --no-tty --promptDefaults --source="$dir"
"$dir/prepare.sh"
exec chezmoi apply --force --no-tty
