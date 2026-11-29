# The prompt:   ~/hyprwm  main  3.2s ✗1 ❯
#   the folder (last three levels), the git branch, how long the last command
#   took (from 2 s on), its exit code when it failed, then ❯ (# as root).
#   user@host first over SSH; (venv) when a Python venv is active.
# It starts no programs: the branch is read from .git/HEAD with zsh's own
# `read`, the time comes from $EPOCHREALTIME. Colours are the terminal's
# palette slots (foot.ini), so they match the Horizon colours.
#
# It also tells foot where you are: the window title (the folder, or the
# command running), the current folder (OSC 7) and where each prompt starts
# (OSC 133), so Ctrl+Shift+Z / X in foot jump between prompts.
zmodload zsh/datetime

__p_find_branch() {
    __p_branch=''
    local dir=$PWD head line gitdir
    while :; do
        if [[ -f $dir/.git/HEAD ]]; then
            read -r head < "$dir/.git/HEAD"
            break
        elif [[ -f $dir/.git ]]; then                # a worktree or submodule: .git names the real folder
            read -r line < "$dir/.git"
            gitdir=${line#gitdir: }
            [[ $gitdir == /* ]] || gitdir=$dir/$gitdir
            read -r head < "$gitdir/HEAD" 2>/dev/null
            break
        fi
        [[ -z $dir ]] && return
        dir=${dir%/*}
    done
    if [[ $head == 'ref: refs/heads/'* ]]; then __p_branch=${head#ref: refs/heads/}
    elif [[ -n $head ]]; then __p_branch=${head[1,7]}
    fi
}

__p_preexec() {
    __p_start=$EPOCHREALTIME
    print -Pn -- "\e]2;${1[1,60]//\%/%%}\a"    # title: the command (% kept literal)
}

__p_precmd() {
    local exit_code=$? took='' p=''
    if [[ -n $__p_start ]]; then
        local -F secs=$(( EPOCHREALTIME - __p_start ))
        unset __p_start
        if (( secs >= 2 )); then
            if (( secs >= 60 )); then took=$(printf '%dm%02ds' $(( int(secs) / 60 )) $(( int(secs) % 60 )))
            else took=$(printf '%.1fs' $secs); fi
        fi
    else
        exit_code=0                                  # Enter on an empty line: don't repeat an old failure
    fi

    print -Pn -- '\e]2;%~\a'                          # title: the folder
    printf '\e]7;file://%s%s\e\\' "$HOST" "${PWD// /%20}"
    printf '\e]133;A\e\\'

    __p_find_branch
    [[ -n $SSH_CONNECTION ]] && p+="%F{8}%n@%m "
    [[ -n $VIRTUAL_ENV ]] && p+="%F{8}(${VIRTUAL_ENV:t}) "
    p+="%f%B%3~%b"
    [[ -n $__p_branch ]] && p+="  %F{4}${__p_branch//\%/%%}"
    [[ -n $took ]] && p+="  %F{8}${took}"
    (( exit_code != 0 )) && p+="  %F{1}✗${exit_code}"
    if (( EUID == 0 )); then p+=" %F{1}#"
    elif (( exit_code != 0 )); then p+=" %F{1}❯"
    else p+=" %F{2}❯"
    fi
    PROMPT="${p}%f "
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec __p_preexec
# first, so it sees the last command's exit code before anything else runs
precmd_functions=(__p_precmd ${precmd_functions:#__p_precmd})
