# ── history: big, no duplicates, shared between terminals as you go ──
HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
[[ -d ${HISTFILE:h} ]] || mkdir -p "${HISTFILE:h}"
HISTSIZE=50000
SAVEHIST=50000
HISTORY_IGNORE='(ls|ll|la|cd|pwd|exit|clear|history)'
setopt share_history            # every terminal sees new commands right away
setopt extended_history         # with the time they ran
setopt hist_ignore_all_dups     # one copy of each command
setopt hist_ignore_space        # a command starting with a space isn't kept
setopt hist_reduce_blanks
setopt hist_verify              # !! and friends show the command before running it

# ── behaviour ──
setopt auto_cd                  # a folder's name on its own goes into it
setopt auto_pushd pushd_ignore_dups pushd_silent   # cd - and cd -2 go back
setopt interactive_comments     # # starts a comment at the prompt too
setopt extended_glob            # ** for any depth, ^ and ~ to exclude
setopt no_beep
WORDCHARS=${WORDCHARS//[\/.-]}  # Ctrl+W / Ctrl+Backspace stop at / . -

# ── completion ──
# The completion list is cached; it's rebuilt once a day (new commands and
# packages), so a new terminal doesn't scan everything again.
autoload -Uz compinit
__dump=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump
[[ -d ${__dump:h} ]] || mkdir -p "${__dump:h}"
if [[ ! -s $__dump || -n $__dump(#qN.mh+24) ]]; then compinit -d "$__dump"
else compinit -C -d "$__dump"; fi
unset __dump

zmodload zsh/complist
zstyle ':completion:*' menu select                       # Tab again walks the list
zstyle ':completion:*' matcher-list 'm:{a-zA-Z-_}={A-Za-z_-}' 'r:|=*' 'l:|=* r:|=*'   # any case; - and _ alike; also inside words
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{8}%d%f'
zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completion"

# ── keys (emacs style, like bash) ──
bindkey -e
# Up / Down search the history for what you have typed so far
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search   '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search '^[OB' down-line-or-beginning-search
bindkey '^[[H' beginning-of-line '^[OH' beginning-of-line '^[[1~' beginning-of-line
bindkey '^[[F' end-of-line       '^[OF' end-of-line       '^[[4~' end-of-line
bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word   '^[[1;5D' backward-word   # Ctrl+Right / Left
bindkey '^H' backward-kill-word  '^[[3;5~' kill-word        # Ctrl+Backspace / Delete
bindkey -M menuselect '^[[Z' reverse-menu-complete          # Shift+Tab in the list
