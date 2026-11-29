# Fish-like help, from Fedora's packages (zsh-autosuggestions,
# zsh-syntax-highlighting). Syntax highlighting has to come last.

# autosuggestions: the rest of a past command in dim grey; → or End takes it
if [[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
    ZSH_AUTOSUGGEST_STRATEGY=(history completion)
    ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200          # no suggestions for long pastes
    source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi

# syntax highlighting: commands green, unknown ones red, paths underlined
if [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    typeset -gA ZSH_HIGHLIGHT_STYLES
    ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=1'
    ZSH_HIGHLIGHT_STYLES[command]='fg=2'
    ZSH_HIGHLIGHT_STYLES[builtin]='fg=2'
    ZSH_HIGHLIGHT_STYLES[alias]='fg=2'
    ZSH_HIGHLIGHT_STYLES[function]='fg=2'
    ZSH_HIGHLIGHT_STYLES[precommand]='fg=2,underline'
    ZSH_HIGHLIGHT_STYLES[path]='underline'
    ZSH_HIGHLIGHT_STYLES[comment]='fg=8'
    ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=3'
    ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=3'
    source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
