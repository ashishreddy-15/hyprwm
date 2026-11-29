# Every zsh reads this first (logins, terminals, scripts): keep it small and
# silent. The config itself is in ~/.config/zsh (stow package `zsh`).
export ZDOTDIR="$HOME/.config/zsh"

# your own programs first; -U keeps each folder once
typeset -U path PATH
path=("$HOME/.local/bin" $path)
export PATH

export BROWSER="$HOME/.local/opt/zen/zen"
