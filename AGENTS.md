# Dotfiles

Personal settings for Linux, macOS and dev containers, managed with chezmoi. Read `readme.md` for setup and daily use.

## Rules

- This repo is public. Never add names, email addresses, keys, internal addresses or employer details.
- Keep it general purpose. Languages, databases and other project tools belong in each project.
- `master` is live: every new dev container pulls it.
- Never overwrite `~/.gitconfig` or `~/.ssh/config`. A work machine keeps its own settings there.
- `install_firefox.sh` overwrites a live Firefox profile. Warn before running it.

## Layout

- `home/` is the chezmoi source. Everything outside it is documentation, installers and tests.
- `home/.chezmoi.toml.tmpl` works out the kind of machine. Templates use `.container`, `.personal`, `.desktopApps` and `.chezmoi.os`.
- `home/.chezmoiignore` decides which files each kind of machine gets.
- `home/.chezmoidata/` lists packages, MCP servers and the local model port.
- `home/.chezmoitemplates/` holds content used in more than one place.
- `home/.chezmoiscripts/` runs in number order on every apply, so each script must be safe to repeat.

## Conventions

- Apps such as Claude Code, VS Code and Zed write to their own settings files. Use a `modify_` template that changes only our keys, or `create_` for a file the user takes over.
- A container can't ask questions. It counts as personal only if the host's `~/.gitconfig` has `dotfiles.personal = true`; otherwise it gets the cautious defaults.
- `install_devcontainer.sh` must keep its name and never prompt. VS Code and the `dotfiles` feature call it.

## Checks

```sh
shellcheck install*.sh tests/run.sh
tests/run.sh               # every kind of machine, in throwaway home folders
tests/run.sh work_host     # one of them
```

Commit subjects are Conventional Commits.
