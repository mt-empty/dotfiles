#!/bin/bash
# Sets up a Linux or macOS machine. Shows every change and asks before making any.
# --yes skips the questions and uses the defaults (a Mac counts as a work machine).
set -euo pipefail
dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
yes=no; [ "${1-}" != --yes ] || yes=yes
export DOTFILES_CONTAINER=0 PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

if ! command -v chezmoi >/dev/null; then
    if command -v brew >/dev/null; then
        brew install chezmoi
    else
        installer="$(curl -fsSL https://get.chezmoi.io)"
        sh -c "$installer" -- -b "$HOME/.local/bin"
    fi
fi

if [ $yes = yes ]; then
    chezmoi init --source="$dir" --promptDefaults --no-tty
else
    chezmoi init --source="$dir"
    chezmoi diff --exclude=scripts
    echo
    echo "Applying also installs the packages in home/.chezmoidata/packages.yaml, and desktop apps if you said yes."
    read -rp "Apply these changes? [y/N] " answer
    [[ "$answer" =~ ^[Yy]$ ]] || { echo "Nothing was changed. Run 'chezmoi apply' when you're ready."; exit 0; }
fi

# Copy what is there now, following links, so any file can be put back by hand.
backup="$HOME/.local/state/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
(umask 077 && mkdir -p "$backup")
{ chezmoi managed --include=files; echo .gitconfig.local; } | while IFS= read -r file; do
    [ -f "$HOME/$file" ] || continue
    mkdir -p "$backup/$(dirname "$file")"
    cp -Lp "$HOME/$file" "$backup/$file"
done
echo "Previous files are saved in $backup"

chezmoi apply --force

if [ "$(uname)" = Linux ] && [ "$(basename "${SHELL:-}")" != zsh ] && [ $yes = no ]; then
    chsh -s "$(command -v zsh)" || echo "WARNING: could not change your shell to zsh"
fi
echo "Done. Next: set up commit signing for this machine, see readme.md."
