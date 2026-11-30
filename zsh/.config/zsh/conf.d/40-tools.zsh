# fzf, zoxide, bat and SDKMAN:
#   Ctrl+R       search the history          Ctrl+T    pick files into the command line
#   Alt+C        go into a folder below       ** Tab    fuzzy completion, e.g. `nvim **<Tab>`
#   z <part>     jump to a folder you use     zi        pick one with fzf
#   sdk ...      SDKMAN (Java, Maven): loaded the first time you use it
# Kept fast: fzf's key bindings come from the files the package ships, and
# zoxide's setup is cached to a file (rebuilt when zoxide is updated).

if (( $+commands[fzf] )); then
    if (( $+commands[fd] )); then
        export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
        export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
        export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
    fi
    # the terminal's own palette: -1 its default colours, 0-15 its slots
    export FZF_DEFAULT_OPTS="--height=45% --layout=reverse --border=rounded --info=inline-right \
--prompt='❯ ' --pointer='▌' --marker='●' --scrollbar='│' \
--color=bg:-1,bg+:-1,fg:-1,fg+:-1:bold,hl:4,hl+:4:bold \
--color=border:8,prompt:4,pointer:4,marker:2,info:8,spinner:8 \
--color=header:8,gutter:-1,separator:8,scrollbar:8,label:8,query:-1"
    if (( $+commands[bat] )); then
        export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:300 {}'"
    else
        export FZF_CTRL_T_OPTS="--preview 'head -300 {}'"
    fi
    export FZF_ALT_C_OPTS="--preview 'ls -A --color=always --group-directories-first {} | head -100'"
    [[ -r /usr/share/fzf/shell/key-bindings.zsh ]] && source /usr/share/fzf/shell/key-bindings.zsh
    [[ -r /usr/share/fzf/shell/completion.zsh ]] && source /usr/share/fzf/shell/completion.zsh
fi

(( $+commands[bat] )) && export BAT_THEME=ansi    # bat in the terminal's colours

if (( $+commands[zoxide] )); then
    __zcache=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zoxide-init.zsh
    if [[ ! -s $__zcache || $__zcache -ot ${commands[zoxide]} ]]; then
        mkdir -p "${__zcache:h}" && zoxide init zsh > "$__zcache"
    fi
    source "$__zcache"      # records a folder only when you change folder
    unset __zcache
fi

# SDKMAN's own setup takes longer than the rest of zsh, so `sdk` loads it the
# first time you run it. java and mvn are on the PATH already (.zshenv).
if [[ -s $SDKMAN_DIR/bin/sdkman-init.sh ]]; then
    sdk() { unfunction sdk; source "$SDKMAN_DIR/bin/sdkman-init.sh" && sdk "$@" }
fi
