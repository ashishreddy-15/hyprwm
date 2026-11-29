# Aliases and small functions (from the dotfiles' bash config).

# ── root: doas once setup/doas.sh has set it up; sudo is the fallback ──
if (( $+commands[doas] )) && [[ -e /etc/doas.conf ]]; then __root=doas; else __root=sudo; fi

# ── dnf ──
alias din="$__root dnf install"
alias dup="$__root dnf upgrade"
alias drm="$__root dnf remove"

# sudo is only the fallback: at the prompt, `sudo …` doesn't run. It reminds
# you to use doas and puts the doas version on the next prompt (press Enter).
# When doas really doesn't work: `command sudo …` runs the real sudo.
if [[ $__root == doas ]]; then
    sudo() {
        print -P "%F{3}sudo is the fallback here: use doas.%f %F{8}(real sudo: command sudo …)%f" >&2
        print -z -- "doas ${(j: :)${(q-)@}}"
        return 1
    }
fi
unset __root
alias dse='dnf search'
alias dinfo='dnf info'                  # about one package
alias dprov='dnf provides'              # which package has this file or command
alias dls='dnf list --installed'
alias dhist='dnf history'

# ── files ──
alias ls='ls --color=auto --group-directories-first'
alias ll='ls -lh'
alias la='ls -lAh'
alias lt='ls -lht'                      # newest first
alias cp='cp -i'                        # ask before overwriting
alias cpp='rsync -ah --info=progress2'
alias mv='mv -i'
alias rm='rm -I'                        # ask once before deleting more than three files, or folders
alias df='df -h'
alias du='du -h'
alias free='free -h'
alias ip='ip -c'
alias grep='grep --color=auto'

# ── moving around (auto_cd: `..` alone also works) ──
alias ...='cd ../..'
alias ....='cd ../../..'
alias dots='cd ~/hyprwm'
mkcd() { mkdir -p -- "$1" && cd -- "$1"; }

# ── git ──
alias g='git'
alias gs='git status -sb'
alias gd='git diff'
alias gds='git diff --staged'
alias ga='git add'
alias gc='git commit'
alias gca='git commit --amend'
alias gp='git push'
alias gl='git pull'
alias gsw='git switch'
alias glog='git log --oneline --graph --decorate -20'

# ── systemd ──
alias sc='systemctl'
alias scu='systemctl --user'
alias jf='journalctl -f'                # follow the system log
alias jfu='journalctl --user -f'        # follow your user services' log

# ── the shell itself ──
alias reload='exec zsh'                 # a fresh zsh with the config read again
