# Every zsh reads this first (logins, terminals, scripts): keep it small and
# silent. The config itself is in ~/.config/zsh (stow package `zsh`).
export ZDOTDIR="$HOME/.config/zsh"

# your own programs first; -U keeps each folder once
typeset -U path PATH
path=("$HOME/.local/bin" $path)

# SDKMAN (Java, Maven): the default version of each tool it installed, found
# without loading SDKMAN (the `sdk` command loads it on first use, 40-tools)
export SDKMAN_DIR="$HOME/.sdkman"
path=("$HOME/.local/bin" "$SDKMAN_DIR"/candidates/*/current/bin(N) $path)
[[ -d $SDKMAN_DIR/candidates/java/current ]] && export JAVA_HOME="$SDKMAN_DIR/candidates/java/current"
export PATH

export BROWSER="$HOME/.local/opt/zen/zen"
