# Common aliases (all platforms)
alias gs='git status'
alias ga='git add .'
alias gc='git commit -m'
alias gp='git push'
alias gl='git pull'
alias gpf='git push --force-with-lease'
alias gpm='git pull origin "$(git_main_branch)"' # git_main_branch comes from Oh My Zsh

gcaf() {
  git diff --cached --quiet && { echo "gcaf: nothing staged to amend"; return 1; }
  git commit --amend --no-edit && git push --force-with-lease
}

if (( $+commands[eza] )); then
  alias ls='eza --icons'
  alias ll='eza -lah --icons'
  alias la='eza -la --icons'
  alias lt='eza --tree --icons'
elif [[ $OSTYPE == darwin* ]]; then
  alias ll='ls -lAhG'
else
  alias ll='ls -lAh --color=auto'
fi
# Debian and Ubuntu install fd as fdfind
(( $+commands[fd] )) || { (( $+commands[fdfind] )) && alias fd=fdfind; }
