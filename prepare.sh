#!/bin/bash
# Run by both installers before chezmoi changes anything: saves a copy of the files it may replace, then
# removes the links that the old installer made into this repo. Links to anywhere else are never touched.
set -euo pipefail
repo="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$HOME"
code_dirs=(.config/Code/User "Library/Application Support/Code/User")

if [ -L .config ]; then
    echo "ERROR: ~/.config is a link, and chezmoi would replace it with a folder. Nothing was changed." >&2
    exit 1
fi

# True if link $1 points at file $2 in a checkout of this repo. Sets $root to that checkout.
ours() {
    local target
    [ -L "$1" ] || return 1
    target="$(readlink "$1")"
    [[ "$target" == /*/"$2" ]] || return 1
    root="${target%/"$2"}"
    [ "$root" -ef "$repo" ] || [[ "$(git -C "$root" remote get-url origin 2>/dev/null)" =~ [:/]mt-empty/dotfiles(\.git)?/?$ ]]
}
tracked() { git -C "$root" show "HEAD:$1" 2>/dev/null || true; }

# Updating the old checkout in place deletes the files these links point at, and what the apps saved in them.
if [ "${DOTFILES_CONTAINER-}" != 1 ]; then
    lost=()
    check() { if ours "$1" "$2" && [ ! -e "$1" ]; then lost+=("$1"); fi; }
    check .gitconfig .gitconfig
    check .ssh/config .ssh/config
    check .config/gh/config.yml .config/gh/config.yml
    check .claude/settings.json .config/claude/settings.json
    check .config/zed/settings.json .config/zed/settings.json
    for code in "${code_dirs[@]}"; do check "$code/settings.json" .config/vscode/settings.json; done
    if [ ${#lost[@]} -gt 0 ]; then
        {
            echo "ERROR: these links point at files that no longer exist, so their settings can't be kept:"
            printf '  ~/%s\n' "${lost[@]}"
            echo "Go back to the old version with 'git checkout b937926' in the old dotfiles folder, restore any changes"
            echo "you stashed there, then run install.sh from a new clone. Or delete the links if you don't need them."
            echo "Nothing was changed."
        } >&2
        exit 1
    fi
fi

# Copy what is there now, following links, so any file can be put back by hand.
backup="$HOME/.local/state/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
files="$(chezmoi managed --include=files)"
while IFS= read -r file; do
    [ -f "$file" ] || continue
    (umask 077 && mkdir -p "$backup/$(dirname "$file")")
    cp -Lp "$file" "$backup/$file"
done < <(printf '%s\n' "$files" .gitconfig .gitconfig.local .ssh/config .config/gh/config.yml | sort -u)
[ ! -d "$backup" ] || echo "Previous files are saved in $backup"

drop() { if ours "$1" "$2"; then echo "  removing old link ~/$1"; rm "$1"; fi; }
# Apps and people changed these files through the link, so keep what is there.
keep() {
    ours "$1" "$2" || return 0
    [ -s "$1" ] || { drop "$1" "$2"; return; }
    echo "  replacing old link ~/$1 with a copy"
    new="$(mktemp)"
    cat "$1" > "$new"
    rm "$1"
    mv "$new" "$1"
}
keep_if_changed() {
    if ours "$1" "$2" && [ "$(tracked "$2")" = "$(cat "$1" 2>/dev/null)" ]; then drop "$1" "$2"; else keep "$1" "$2"; fi
}

if ours .gitconfig .gitconfig; then
    new="$(mktemp)" base="$(mktemp)" shared=()
    tracked .gitconfig > "$base"
    while IFS= read -r -d '' entry; do shared+=("$entry"); done < <(git config -f "$base" -z --list)
    is_shared() { local s; for s in ${shared[@]+"${shared[@]}"}; do [ "$s" != "$1" ] || return 0; done; return 1; }
    # `git config --global` wrote through the link. Copy only what it added to the tracked file.
    if [ -f .gitconfig ]; then
        while IFS= read -r -d '' entry; do
            key="${entry%%$'\n'*}" value="${entry#*$'\n'}"
            [ "$key" != "$entry" ] || value=true
            # VS Code's own helper is recreated for each session
            if is_shared "$entry" || [[ "$value" == *vscode-remote-containers* ]]; then continue; fi
            git config -f "$new" --add "$key" "$value"
        done < <(git config -f .gitconfig --no-includes -z --list)
    fi
    [ ! -f .gitconfig.local ] || cat .gitconfig.local >> "$new"
    # Signing used to be on for every machine. Keep it only where a key is set.
    if git config -f "$new" --get user.signingkey >/dev/null; then
        git config -f "$new" --get gpg.format >/dev/null || git config -f "$new" gpg.format openpgp
        git config -f "$new" --get commit.gpgsign >/dev/null || git config -f "$new" commit.gpgsign true
    fi
    echo "  replacing old link ~/.gitconfig with this machine's own settings"
    rm .gitconfig "$base"
    mv "$new" .gitconfig
    [ ! -f .gitconfig.local ] || mv .gitconfig.local .gitconfig.local.migrated
fi

if ours .claude/settings.json .config/claude/settings.json; then
    keep .claude/settings.json .config/claude/settings.json
    # The old file turned auto mode on for every machine. The template turns it back on for personal ones.
    if [ -f .claude/settings.json ]; then
        # shellcheck disable=SC2016 # a chezmoi template, not shell
        new="$(chezmoi execute-template '{{ $s := include (joinPath .chezmoi.homeDir ".claude/settings.json") | fromJson }}{{ if eq (dig "permissions" "defaultMode" "" $s) "auto" }}{{ $s = deleteValueAtPath "permissions.defaultMode" $s }}{{ end }}{{ $s | toPrettyJson }}')"
        printf '%s\n' "$new" > .claude/settings.json
    fi
fi
keep .config/zed/settings.json .config/zed/settings.json
for code in "${code_dirs[@]}"; do
    keep "$code/settings.json" .config/vscode/settings.json
    keep "$code/mcp.json" .config/vscode/mcp.json
    for f in keybindings.json prompts/agent-browser.instructions.md; do drop "$code/$f" ".config/vscode/$f"; done
done
keep_if_changed .ssh/config .ssh/config
keep_if_changed .config/gh/config.yml .config/gh/config.yml

for f in .zshrc .vimrc .inputrc .fzf.zsh zshrc.d .cargo/config.toml .local/bin/ghostty-quake \
    .config/{tmux,nvim,bat/config,ghostty/config,zed/keymap.json,ripgrep/config,fd/config} \
    .config/{tealdeer/config.toml,pnpm/rc,uv/uv.toml,containers/containers.conf}; do
    drop "$f" "$f"
done
drop .curlrc .config/curl/config
drop .kiro/settings/mcp.json .config/agent/mcp.json

# The old installer bound Ctrl+Escape to a Ghostty script that is gone. Changing it needs a desktop session.
keys=/org/gnome/settings-daemon/plugins/media-keys
ghostty="$keys/custom-keybindings/custom-ghostty/"
if command -v dconf >/dev/null && [ -n "${DBUS_SESSION_BUS_ADDRESS-}" ] \
    && [[ "$(dconf read "${ghostty}command" 2>/dev/null || true)" == *ghostty-quake* ]]; then
    echo "  removing the old Ghostty shortcut"
    list="$(dconf read "$keys/custom-keybindings" | sed "s#'$ghostty', ##; s#, '$ghostty'##; s#'$ghostty'##")"
    [ "$list" != "[]" ] || list="@as []"
    { dconf write "$keys/custom-keybindings" "$list" && dconf reset -f "$ghostty"; } \
        || echo "WARNING: could not remove the old Ghostty shortcut. Remove it in GNOME's keyboard settings."
fi
