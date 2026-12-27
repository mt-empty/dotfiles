#!/bin/bash
# Copilot and pi read ~/.agents/skills. Claude Code doesn't, so link each skill into its folder.
# The folder itself can't be a link, because Claude Code downloads its own skills there.
set -euo pipefail
shopt -s nullglob
dest="$HOME/.claude/skills"
[ ! -L "$HOME/.claude" ] || exit 0
mkdir -p "$dest"
for link in "$dest"/*; do
    if [ -L "$link" ] && [ ! -e "$link" ] && [[ "$(readlink "$link")" == "$HOME/.agents/skills/"* ]]; then rm "$link"; fi
done
for skill in "$HOME"/.agents/skills/*/; do
    skill="${skill%/}"
    name="${skill##*/}"
    if [ -e "$dest/$name" ] && [ ! -L "$dest/$name" ]; then
        echo "WARNING: ~/.claude/skills/$name already exists, so it was not linked"
    else
        ln -sfn "$skill" "$dest/$name"
    fi
done
