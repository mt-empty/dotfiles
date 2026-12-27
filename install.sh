#!/bin/bash
# Sets up a Linux or macOS machine. Shows the file changes and asks before making any.
# --yes skips the questions and uses the defaults (a Mac counts as a work machine).
set -euo pipefail
dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
yes=no; [ "${1-}" != --yes ] || yes=yes
export DOTFILES_CONTAINER=0 PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

if ! command -v chezmoi >/dev/null; then
    installer="$(curl -fsSL https://get.chezmoi.io)"
    sh -c "$installer" -- -b "$HOME/.local/bin"
fi

if [ $yes = yes ]; then
    chezmoi init --source="$dir" --promptDefaults --no-tty
else
    chezmoi init --source="$dir"
    chezmoi diff --exclude=scripts
    echo
    echo "Applying also:"
    echo "  - saves a copy of the files it replaces"
    echo "  - removes links and the Ghostty shortcut made by the old version of these dotfiles"
    echo "  - installs the packages in home/.chezmoidata/packages.yaml, and desktop apps if you said yes"
    if [ "$(uname)" = Darwin ] && ! command -v brew >/dev/null; then echo "  - installs Homebrew"; fi
    read -rp "Apply these changes? [y/N] " answer
    [[ "$answer" =~ ^[Yy]$ ]] || { echo "Nothing was changed. Run install.sh again when you're ready."; exit 0; }
fi

"$dir/prepare.sh"

if [ "$(uname)" = Darwin ] && ! command -v brew >/dev/null && [ -z "${DOTFILES_SKIP_PACKAGES-}" ]; then
    installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ $yes = yes ]; then export NONINTERACTIVE=1; fi
    /bin/bash -c "$installer" || echo "WARNING: could not install Homebrew"
fi

result=0
chezmoi apply --force || result=$?

if [ "$(uname)" = Linux ] && [ "$(basename "${SHELL:-}")" != zsh ] && [ $yes = no ] && command -v zsh >/dev/null; then
    chsh -s "$(command -v zsh)" || echo "WARNING: could not change your shell to zsh"
fi
if [ $result != 0 ]; then
    echo "Some steps failed, see above. Run 'chezmoi apply' to try them again." >&2
    exit $result
fi
echo "Done. Next: set up commit signing for this machine, see readme.md."
