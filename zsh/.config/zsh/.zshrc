# zsh for the Horizon setup: plain zsh, no framework, so a new terminal
# starts in a few milliseconds. Each part is a file in conf.d, read in order:
#   10-options   history, completion, keys
#   20-aliases   dnf, files, git, systemd
#   30-prompt    ~/hyprwm  main  3.2s ✗1 ❯   (and the terminal's title)
#   40-tools     fzf, zoxide, bat, sdk (SDKMAN)
#   90-plugins   autosuggestions, syntax highlighting (last, as they need)
# Change one, then `reload` (a fresh zsh in this terminal).
for __f in "$ZDOTDIR"/conf.d/*.zsh(N); do source "$__f"; done
unset __f
