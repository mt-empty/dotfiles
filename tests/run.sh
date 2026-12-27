#!/bin/bash
# Installs the dotfiles into throwaway home folders and checks the result. Needs chezmoi, git, zsh and jq.
# Usage: tests/run.sh [scenario...]
# shellcheck disable=SC2329,SC2088,SC2086,SC2012 # functions run by name; tildes are messages; one-word variables; known file names
set -euo pipefail
repo="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
tmp="$(cd -P -- "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME ZDOTDIR ZSH ZSH_CUSTOM HISTFILE CLAUDE_CONFIG_DIR REMOTE_CONTAINERS CODESPACES
export DOTFILES_SKIP_PACKAGES=1 DOTFILES_HOST_GITCONFIG="$tmp/no-host-gitconfig" # not the real one, when run in a container
mac=no; [ "$(uname)" != Darwin ] || mac=yes
if [ $mac = yes ]; then code="Library/Application Support/Code/User"; else code=.config/Code/User; fi

fail() { echo "FAIL: $*"; exit 1; }
has() { [ -e "$HOME/$1" ] || fail "missing ~/$1"; }
hasnt() { [ ! -e "$HOME/$1" ] && [ ! -L "$HOME/$1" ] || fail "~/$1 should not exist"; }
is() { [ "$1" = "$2" ] || fail "$3: expected '$2', got '$1'"; }
json() { jq -r "$2" "$HOME/$1"; }
snapshot() { (cd "$HOME" && find . \( -name .git -o -name .oh-my-zsh -o -name .local -o -path ./.config/chezmoi -o -name undo -o -name '.zcompdump*' -o -name .zsh_history -o -name .cache \) -prune -o \( -type f -o -type l \) -print | LC_ALL=C sort | while IFS= read -r f; do [ -f "$f" ] && printf '%s %s\n' "$(cksum < "$f")" "$f" || echo "link $f"; done); }

common() {
    for f in .zshrc .vimrc .config/git/config .gitconfig .claude/settings.json .claude/CLAUDE.md .copilot/copilot-instructions.md .agents/skills/bugbot/SKILL.md .claude/skills/bugbot/SKILL.md; do has "$f"; done
    [ -z "$(find "$HOME" -maxdepth 6 -type l ! -exec test -e {} \; -print)" ] || fail "dangling links"
    [ ! -L "$HOME/.gitconfig" ] || fail "~/.gitconfig is a link"
    is "$(cd / && git config --get pull.rebase)" true "shared Git settings"
    is "$(cd / && git config --get diff.external || true)" "" "external diff"
    json .claude/settings.json . >/dev/null
    out="$(cd / && zsh -ic exit 2>&1 </dev/null)" || fail "zsh exited with an error: $out"
    is "$out" "" "zsh startup output"
    if grep -rnE '172\.(1[6-9]|2[0-9]|3[01])\.|[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.(com|org|net)' "$repo/home" | grep -v 'git@github.com'; then fail "private details in the repo"; fi
}
twice() { before="$(snapshot)"; "$@" >/dev/null; after="$(snapshot)"; [ "$before" = "$after" ] || { diff <(echo "$before") <(echo "$after") || true; fail "a second run changed files"; }; }
as_work() { mkdir -p "$HOME/.config/chezmoi"; printf '[data]\n    work = %s\n' "$1" > "$HOME/.config/chezmoi/chezmoi.toml"; }
mode() { is "$(ls -ld "$HOME/$1" | cut -c2-10)" "$2" "permissions of ~/$1"; }
new_home() { export HOME="$tmp/$1"; mkdir "$HOME"; }

personal_host() {
    as_work false
    "$repo/install.sh" --yes; common
    is "$(json .claude/settings.json .permissions.defaultMode)" auto "Claude auto mode"
    is "$(json .claude.json '.mcpServers["chrome-devtools"].command')" npx "Claude MCP"
    is "$(json .copilot/mcp-config.json '.mcpServers["chrome-devtools"].tools[0]')" '*' "Copilot MCP"
    is "$(json "$code/mcp.json" '.servers["chrome-devtools"].type')" stdio "VS Code MCP"
    is "$(json "$code/settings.json" '."terminal.integrated.enableFileLinks"')" notRemote "terminal links"
    is "$(json "$code/chatLanguageModels.json" '.[0].url')" http://127.0.0.1:8099/v1 "VS Code local model"
    is "$(json .pi/agent/models.json '.providers.local | "\(.baseUrl) \(.models | length)"')" "http://127.0.0.1:8099/v1 0" "pi local model"
    is "$(json .copilot/providers.json '.providers[0].baseUrl + " \(.models | length)"')" "http://127.0.0.1:8099/v1 0" "Copilot local model"
    is "$(json .config/zed/settings.json '.language_models.openai_compatible.local | "\(.api_url) \(.available_models | length)"')" "http://127.0.0.1:8099/v1 0" "Zed local model"
    is "$(git config --global dotfiles.personal)" true "personal marker"
    # Choices made in the apps survive the next apply
    for edit in '.claude/settings.json|.theme="light"|.permissions.allow=["Bash(ls)"]' ".config/zed/settings.json|.language_models.openai_compatible.local.available_models=[{\"name\":\"mine\"}]|.agent={\"x\":1}" "$code/chatLanguageModels.json|.[0].name=\"local\"|.[0].models=[{\"id\":\"mine\"}]"; do
        IFS='|' read -r f a b <<< "$edit"; jq "$a | $b" "$HOME/$f" > "$tmp/$$.json"; cat "$tmp/$$.json" > "$HOME/$f"
    done
    "$repo/install.sh" --yes >/dev/null
    is "$(json .claude/settings.json '.theme + .permissions.allow[0] + .permissions.defaultMode')" "lightBash(ls)auto" "Claude edits"
    is "$(json .config/zed/settings.json '.language_models.openai_compatible.local.available_models[0].name')" mine "Zed model edit"
    is "$(json "$code/chatLanguageModels.json" '.[0].models[0].id + " \(length)"')" "mine 1" "VS Code model edit"
    twice "$repo/install.sh" --yes
}
work_host() {
    [ $mac = yes ] || as_work true # a Mac must default to work
    mkdir -p "$HOME/.ssh" "$HOME/.claude" "$HOME/$code"
    printf '[user]\n\tname = Worker\n\temail = w@corp.invalid\n' > "$HOME/.gitconfig"
    printf 'Host git.corp.invalid\n    ProxyJump bastion\n' > "$HOME/.ssh/config"
    echo 'export CORP=1' > "$HOME/.zshrc"
    echo '{"permissions":{"defaultMode":"plan"},"env":{"CORP":"1"}}' > "$HOME/.claude/settings.json"
    printf '{\n  // corp proxy\n  "http.proxy": "http://proxy.corp.invalid",\n}\n' > "$HOME/$code/settings.json"
    mkdir -p "$HOME/.config/zed"
    echo '{"terminal":{"shell":{"with_arguments":{"program":"/bin/zsh","args":["-l"]}}}}' > "$HOME/.config/zed/settings.json"
    chmod 600 "$HOME/.gitconfig" "$HOME/.claude/settings.json" "$HOME/$code/settings.json"; chmod 700 "$HOME/.claude" "$HOME/.config"
    [ $mac = no ] || chmod 700 "$HOME/Library"
    sums="$(cksum "$HOME/.gitconfig" "$HOME/.ssh/config")"
    "$repo/install.sh" --yes; common
    is "$(cksum "$HOME/.gitconfig" "$HOME/.ssh/config")" "$sums" "work Git and SSH settings"
    for f in .gitconfig .claude/settings.json "$code/settings.json"; do mode "$f" rw-------; done
    mode .claude rwx------; mode .config rwx------; [ $mac = no ] || mode Library rwx------
    is "$(json .config/zed/settings.json '.terminal.shell | tojson')" '{"program":"zsh"}' "Zed shell"
    is "$(json .claude/settings.json '.permissions.defaultMode + .env.CORP')" plan1 "work Claude settings"
    is "$(json "$code/settings.json" '."http.proxy"')" http://proxy.corp.invalid "work VS Code proxy"
    is "$(json "$code/settings.json" '."chat.tools.urls.autoApprove"')" null "URL approvals"
    grep -q CORP "$HOME"/.local/state/dotfiles-backup/*/.zshrc || fail "old .zshrc was not backed up"
    hasnt .pi; hasnt .copilot/providers.json; hasnt "$code/chatLanguageModels.json"
    is "$(json .config/zed/settings.json .language_models)" null "Zed local model"
    twice "$repo/install.sh" --yes
}
# Someone else's dotfiles, linked by file under the same name, by another name, and by folder
links_to_another_repo() {
    as_work true
    corp="$tmp/corp"; mkdir -p "$corp"/{.ssh,git,claude} "$HOME/.ssh"
    git init -q "$corp"; git -C "$corp" remote add origin https://git.corp.invalid/me/dotfiles.git
    printf '[user]\n\tname = Worker\n\temail = w@corp.invalid\n' > "$corp/.gitconfig"; echo 'Host bastion' > "$corp/.ssh/config"; echo '{}' > "$corp/claude/settings.json"
    ln -s "$corp/.gitconfig" "$HOME/.gitconfig"; ln -s "$corp/.ssh/config" "$HOME/.ssh/config"; ln -s "$corp/claude" "$HOME/.claude"
    before="$(cd "$corp" && find . -name .git -prune -o -type f -exec cksum {} +)"
    "$repo/install.sh" --yes
    for f in .gitconfig .ssh/config .claude; do [ -L "$HOME/$f" ] || fail "the link ~/$f was replaced"; done
    is "$(cd "$corp" && find . -name .git -prune -o -type f -exec cksum {} +)" "$before" "the other repo"
    is "$(cd / && git config --get user.email) $(cd / && git config --get pull.rebase)" "w@corp.invalid true" "Git settings"
}
personal_then_work() {
    as_work false; "$repo/install.sh" --yes >/dev/null
    is "$(json .claude/settings.json .permissions.defaultMode)" auto "Claude auto mode"
    as_work true; "$repo/install.sh" --yes
    is "$(json .claude/settings.json .permissions.defaultMode)" null "Claude auto mode after the switch"
    is "$(git config --global dotfiles.personal || true)" "" "personal marker after the switch"
}
container() {
    echo 'export FROM_IMAGE=1' > "$HOME/.zshrc"
    printf '[user]\n\tname = T\n\temail = t@home.invalid\n\tsigningkey = %s\n[gpg]\n\tformat = ssh\n[commit]\n\tgpgsign = true\n[dotfiles]\n\tpersonal = true\n' "$1" > "$HOME/.gitconfig"
    export DOTFILES_CONTAINER=1
    "$repo/install_devcontainer.sh"; common
    grep -q FROM_IMAGE "$HOME"/.local/state/dotfiles-backup/*/.zshrc || fail "the image's .zshrc was not backed up"
    is "$(git config --global commit.gpgsign)" "$2" "container signing"
    is "$(json .claude/settings.json .permissions.defaultMode)" auto "Claude auto mode"
    is "$(json .pi/agent/models.json .providers.local.baseUrl)" http://host.docker.internal:8099/v1 "pi local model"
    for f in .claude.json .copilot/mcp-config.json .config/Code .config/tmux .config/zed .config/bat .ssh Library; do hasnt "$f"; done
    twice "$repo/install_devcontainer.sh"
}
personal_container() { container 'key::ssh-ed25519 AAAATEST' true; }
container_with_key_path() { container '~/.ssh/not-here.pub' false; }
unknown_container() {
    export DOTFILES_CONTAINER=1
    "$repo/install_devcontainer.sh"; common
    is "$(json .claude/settings.json .permissions.defaultMode)" null "auto mode without a personal marker"
    hasnt .pi
}
# Stands in for GNOME's settings, holding one other shortcut next to the Ghostty one
fake_dconf() {
    mkdir -p "$tmp/dconf" "$tmp/bin"
    echo "'/x/ghostty-quake'" > "$tmp/dconf/command"
    echo "['/other/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom-ghostty/']" > "$tmp/dconf/custom-keybindings"
    cat > "$tmp/bin/dconf" <<EOF
#!/bin/sh
case "\$1" in
    read) cat "$tmp/dconf/\${2##*/}" ;;
    write) echo "\$3" > "$tmp/dconf/\${2##*/}" ;;
    reset) rm "$tmp/dconf/command" ;;
esac
EOF
    chmod +x "$tmp/bin/dconf"; export PATH="$tmp/bin:$PATH" DBUS_SESSION_BUS_ADDRESS=fake
}
# A checkout of the old version, with this machine linked to it
old_install() {
    old="$tmp/$1-old/dotfiles"; mkdir -p "$old"/{.config/{claude,nvim,agent,zed,vscode,ghostty,gh},.ssh,zshrc.d,.local/bin} "$HOME"/{.config/{tealdeer,zed,ghostty,gh},.claude,.ssh,.kiro/settings,.local/bin,"$code"}
    touch "$old"/{.zshrc,.config/agent/mcp.json,.config/ghostty/config,.local/bin/ghostty-quake}
    printf 'Host *\n    ServerAliveInterval 60\n' > "$old/.ssh/config"; echo 'editor: nvim' > "$old/.config/gh/config.yml"
    echo '{"permissions":{"defaultMode":"auto"}}' > "$old/.config/claude/settings.json"; echo '{}' | tee "$old/.config/zed/settings.json" > "$old/.config/vscode/settings.json"
    printf '[core]\n\tpager = delta\n[include]\n\tpath = ~/.gitconfig.local\n' > "$old/.gitconfig"
    git init -q "$old"; git -C "$old" remote add origin https://github.com/mt-empty/dotfiles.git
    git -C "$old" add -A; git -C "$old" -c user.name=T -c user.email=t@home.invalid -c commit.gpgsign=false commit -qm old
    for f in .zshrc .gitconfig .ssh/config zshrc.d .config/nvim .config/zed/settings.json .config/gh/config.yml .fzf.zsh .config/tealdeer/config.toml .config/ghostty/config .local/bin/ghostty-quake; do ln -s "$old/$f" "$HOME/$f"; done
    ln -s "$old/.config/claude/settings.json" "$HOME/.claude/settings.json"; ln -s "$old/.config/agent/mcp.json" "$HOME/.kiro/settings/mcp.json"
    ln -s "$old/.config/vscode/settings.json" "$HOME/$code/settings.json"
}
migrate_old_links() {
    as_work false; old_install migrate; fake_dconf
    # What people and apps then saved through the links
    printf '[credential]\n\thelper = "!f() { node /tmp/vscode-remote-containers-1.js; }; f"\n[credential "https://github.com"]\n\thelper = \n\thelper = !/usr/bin/gh auth git-credential\n[url "https://mirror.invalid/"]\n\tinsteadOf = up:\n[safe]\n\tdirectory\n' >> "$old/.gitconfig"
    printf 'Host mine\n    Port 2222\n' >> "$old/.ssh/config"
    echo '{"model":"mine","includeCoAuthoredBy":false,"permissions":{"defaultMode":"auto"}}' > "$old/.config/claude/settings.json"
    printf '{\n  // mine\n  "theme": "One Dark",\n}\n' > "$old/.config/zed/settings.json"
    echo '{"window.zoomLevel":2}' > "$old/.config/vscode/settings.json"
    sum="$(cksum < "$old/.gitconfig")"
    printf '[user]\n\tname = T\n\temail = t@home.invalid\n\tsigningkey = ABCD\n' > "$HOME/.gitconfig.local"
    echo '{"big":9007199254740993,"ratio":0.1,"oauthAccount":{"x":"<&>"},"mcpServers":{"mine":{"command":"y"}}}' > "$HOME/.claude.json"
    "$repo/install.sh" --yes; common
    is "$(cksum < "$old/.gitconfig")" "$sum" "old repo file"
    is "$(json .claude/settings.json '.model + .permissions.defaultMode + (.includeCoAuthoredBy | tostring)')" mineautonull "Claude settings saved through the link"
    is "$(json .config/zed/settings.json '.theme + .agent.dock')" "One Darkright" "Zed settings saved through the link"
    is "$(json "$code/settings.json" '."window.zoomLevel"')" 2 "VS Code settings saved through the link"
    grep -q 'Port 2222' "$HOME/.ssh/config" || fail "SSH host added through the link was lost"
    is "$(head -1 "$HOME/.config/gh/config.yml")" "git_protocol: ssh" "unchanged gh settings"
    is "$(cat "$tmp/dconf/custom-keybindings")" "['/other/']" "GNOME shortcuts"
    [ ! -e "$tmp/dconf/command" ] || fail "Ghostty shortcut is still there"
    for f in .fzf.zsh zshrc.d .config/nvim .kiro/settings/mcp.json .config/ghostty/config .local/bin/ghostty-quake; do hasnt "$f"; done
    is "$(git config --global user.email) $(git config --global gpg.format) $(git config --global commit.gpgsign)" "t@home.invalid openpgp true" "migrated Git identity"
    is "$(git config --global --get-all credential.https://github.com.helper | tail -1)" "!/usr/bin/gh auth git-credential" "gh login helper"
    is "$(git config --global --get-all credential.helper || true)" "" "stale VS Code helper"
    is "$(git config --global url.https://mirror.invalid/.insteadOf) $(git config --global core.pager || true)" "up: " "only settings added through the link"
    grep -q '"big": *9007199254740993' "$HOME/.claude.json" || fail "large number changed"
    is "$(json .claude.json '.oauthAccount.x + .mcpServers.mine.command + .mcpServers["chrome-devtools"].command')" "<&>ynpx" "Claude state"
    twice "$repo/install.sh" --yes
}
migrate_to_work() {
    as_work true; old_install towork
    "$repo/install.sh" --yes
    is "$(json .claude/settings.json .permissions.defaultMode)" null "auto mode from the old version"
}
# The old checkout was updated in place, so the files behind the links are gone
migrate_updated_in_place() {
    as_work false; old_install inplace
    rm "$old/.gitconfig" "$old/.config/zed/settings.json"
    before="$(snapshot)"
    if "$repo/install.sh" --yes; then fail "installed although settings would be lost"; fi
    is "$(snapshot)" "$before" "home folder after refusing"
}

all=(personal_host work_host personal_container container_with_key_path unknown_container links_to_another_repo personal_then_work migrate_old_links migrate_to_work migrate_updated_in_place)
[ $# -gt 0 ] || set -- "${all[@]}"
pids=()
for s in "$@"; do (new_home "$s"; "$s") > "$tmp/$s.log" 2>&1 & pids+=($!); done
bad=0; i=0
for s in "$@"; do
    if wait "${pids[$i]}"; then echo "ok    $s"; else echo "FAIL  $s"; sed 's/^/      /' "$tmp/$s.log" | tail -25; bad=1; fi
    i=$((i + 1))
done
exit $bad
