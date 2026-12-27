#!/bin/bash
# Removes the symlinks that the old installer made into this repo, so chezmoi can write real files.
set -euo pipefail
cd "$HOME"

old_link() { [ -L "$1" ] && [[ "$(readlink "$1")" == */"$2" ]]; }
drop() { if old_link "$1" "$2"; then echo "  removing old link ~/$1"; rm "$1"; fi; }

if old_link .gitconfig .gitconfig; then
    old="$(readlink .gitconfig)"
    new="$(mktemp)"
    [ ! -f .gitconfig.local ] || cat .gitconfig.local > "$new"
    # Git tools wrote credential helpers through the link. VS Code's own helper is recreated for each session.
    if [ -f "$old" ]; then
        while IFS= read -r -d '' entry; do
            key="${entry%%$'\n'*}" value="${entry#*$'\n'}"
            [ "$key" != "$entry" ] || value=""
            [[ "$value" == *vscode-remote-containers* ]] || git config -f "$new" --add "$key" "$value"
        done < <(git config -f "$old" -z --get-regexp '^credential\.' || true)
    fi
    # Signing used to be on for every machine. Keep it only where a key is set.
    if git config -f "$new" --get user.signingkey >/dev/null; then
        git config -f "$new" --get gpg.format >/dev/null || git config -f "$new" gpg.format openpgp
        git config -f "$new" --get commit.gpgsign >/dev/null || git config -f "$new" commit.gpgsign true
    fi
    echo "  replacing old link ~/.gitconfig with this machine's own settings"
    rm .gitconfig
    mv "$new" .gitconfig
    chmod 644 .gitconfig
    [ ! -f .gitconfig.local ] || mv .gitconfig.local .gitconfig.local.migrated
fi

for f in .zshrc .vimrc .inputrc .fzf.zsh zshrc.d .ssh/config .cargo/config.toml .local/bin/ghostty-quake \
    .config/{tmux,nvim,bat/config,ghostty/config,zed/keymap.json,ripgrep/config,fd/config} \
    .config/{tealdeer/config.toml,gh/config.yml,pnpm/rc,uv/uv.toml,containers/containers.conf}; do
    drop "$f" "$f"
done
drop .curlrc .config/curl/config
drop .kiro/settings/mcp.json .config/agent/mcp.json

# These apps saved their own changes through the link, so keep what is there and let chezmoi merge into it.
keep() {
    old_link "$1" "$2" || return 0
    if [ -s "$1" ]; then
        echo "  replacing old link ~/$1 with a copy"
        new="$(mktemp)"; cat "$1" > "$new"; rm "$1"; mv "$new" "$1"
    else
        drop "$1" "$2"
    fi
}
keep .claude/settings.json .config/claude/settings.json
keep .config/zed/settings.json .config/zed/settings.json
for code in .config/Code/User "Library/Application Support/Code/User"; do
    keep "$code/settings.json" .config/vscode/settings.json
    keep "$code/mcp.json" .config/vscode/mcp.json
    for f in keybindings.json prompts/agent-browser.instructions.md; do drop "$code/$f" ".config/vscode/$f"; done
done

# The old installer bound Ctrl+Escape to a Ghostty script that is gone.
keys=/org/gnome/settings-daemon/plugins/media-keys
ghostty="$keys/custom-keybindings/custom-ghostty/"
if command -v dconf >/dev/null && [[ "$(dconf read "${ghostty}command" 2>/dev/null || true)" == *ghostty-quake* ]]; then
    echo "  removing the old Ghostty shortcut"
    list="$(dconf read "$keys/custom-keybindings" | sed "s#'$ghostty', ##; s#, '$ghostty'##; s#'$ghostty'##")"
    [ "$list" != "[]" ] || list="@as []"
    dconf write "$keys/custom-keybindings" "$list"
    dconf reset -f "$ghostty"
fi
