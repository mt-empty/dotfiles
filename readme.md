# Dotfiles

Settings for my Linux machine, my Mac and dev containers, managed with [chezmoi](https://chezmoi.io). Shared by Claude Code, GitHub Copilot and pi.

This repo is **public** and **general purpose**. Names, emails, keys and employer details stay on each machine. Languages, databases and other project tools belong in each project.

## Set up a machine

```sh
git clone https://github.com/mt-empty/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

It asks whether this is a work machine and whether to install desktop apps, shows the file changes, and asks before making any. A Mac defaults to work, without desktop apps. Files it replaces are saved in `~/.local/state/dotfiles-backup`. Existing `~/.gitconfig` and `~/.ssh/config` files are never replaced.

Settings of your own in `~/.zshrc` get replaced, so move them to `~/.zshrc.local`, which is never touched.

### What happens to existing settings

| File | What happens |
|---|---|
| `~/.gitconfig`, `~/.ssh/config`, `gh` settings | Kept as they are, including links to another dotfiles repo |
| VS Code, Zed and Claude Code settings, MCP servers | Merged: your other settings stay, but ours win where both set the same thing. Comments and key order are lost |
| Shell, Vim, tmux, bat and other tool settings, editor shortcuts | Replaced, after a backup |
| `~/.claude/CLAUDE.md` and the same file for Copilot and pi | Replaced, after a backup. Put rules for one machine in `~/.claude/rules/` |

On a work machine, pi, the local model and Claude Code's auto mode are not set up.

### Upgrading from the old symlinked version

Install from a **new** clone, and leave the old folder as it is until you're done. Your apps saved their settings into it, and the installer copies them out.

### Firefox (optional)

`./install_firefox.sh` overwrites `user.js` in your live Firefox profile, after backing it up.

## Dev containers

`install_devcontainer.sh` runs by itself, from either:

- VS Code, through the `dotfiles.repository` setting
- the `dotfiles` feature in [devcontainer-features](https://github.com/mt-empty/devcontainer-features), which also works in Zed

Containers get the shell, Git and agent settings. Tools come from the `my-cli-tools` feature, and editor settings from the host.

New containers use whatever is on `master`, so test before merging.

## Daily use

The files in your home folder are copies. Change the source, then apply it:

| To | Run |
|---|---|
| Edit a file | `chezmoi edit --apply ~/.vimrc` |
| See what would change | `chezmoi diff` |
| Keep a change you made to the copy | `chezmoi re-add ~/.vimrc` |
| Get the latest from GitHub | `chezmoi update` |
| Answer the work question again | `chezmoi init --prompt` |

`re-add` skips files that chezmoi builds from a template or merges into. For those, edit the source.

## Signing

Each machine signs commits with its own SSH key. Until you set this up, commits work but aren't signed.

```sh
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git config --global gpg.format ssh
git config --global user.signingkey "key::$(cat ~/.ssh/id_ed25519.pub)"
git config --global commit.gpgsign true
```

Then add the same public key to GitHub as a **signing key**. A login key doesn't count:

```sh
gh auth refresh -h github.com -s admin:ssh_signing_key
gh ssh-key add ~/.ssh/id_ed25519.pub --type signing
```

- Use the `key::` form, not a file path. Containers copy this setting, and the file doesn't exist there.
- The key must be loaded in your SSH agent: `ssh-add ~/.ssh/id_ed25519`, or `ssh-add --apple-use-keychain ~/.ssh/id_ed25519` on a Mac.
- If you used GPG before, keep that key on GitHub so old commits stay verified.
- Zed doesn't pass your SSH agent to containers. Add the `host-ssh-agent` feature to the project.

## Agents

| What | Where to edit it |
|---|---|
| Instructions for every agent | `home/.chezmoitemplates/agents.md` |
| Skills | `home/dot_agents/skills/` |
| MCP servers on hosts | `home/.chezmoidata/agents.yaml` |
| Local model port | `home/.chezmoidata/agents.yaml` |
| Claude Code settings | `home/private_dot_claude/modify_private_settings.json` |

pi has no built-in MCP support. In containers, MCP servers come from the project's `.mcp.json`.

The local model is a provider called `local` on port 8099, with no models listed. VS Code asks the server for its models. For the others, add yours to `~/.pi/agent/models.json`, `~/.copilot/providers.json` or Zed's settings. Later updates leave your changes alone.

## Tools

Listed in `home/.chezmoidata/packages.yaml`. Changing the list installs the new ones on the next `chezmoi apply`.

Desktop apps (Docker, Firefox, VS Code and Zed) are installed only if you said yes and they're missing. Podman has settings here, but isn't installed.

`git diff` is plain, so agents can read it. Use `git dft` for difftastic.
