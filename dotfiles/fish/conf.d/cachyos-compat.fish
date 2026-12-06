# Plain-Arch stand-in for CachyOS's /usr/share/cachyos-fish-config, which CachyOS sources
# from config.fish and plain Arch (e.g. a VPS) doesn't have. Ports the parts that make sense
# on any Arch machine; leaves out desktop and CachyOS-only bits (done notifications,
# cachyos-rate-mirrors, grub, hwinfo, the fastfetch greeting).
# Does nothing where the CachyOS config exists, so it is safe to install there too.
# Also used on macOS, where the pacman/journald aliases at the end become brew ones.
test -f /usr/share/cachyos-fish-config/cachyos-config.fish; and return

fish_add_path ~/.local/bin ~/.cargo/bin

# Man pages through bat
if command -q bat
    set -gx MANROFFOPT -c
    set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
end

status is-interactive; or return

# No greeting
function fish_greeting
end

# !! and !$ (https://github.com/oh-my-fish/plugin-bang-bang)
function __history_previous_command
    switch (commandline -t)
        case "!"
            commandline -t $history[1]; commandline -f repaint
        case "*"
            commandline -i !
    end
end

function __history_previous_command_arguments
    switch (commandline -t)
        case "!"
            commandline -t ""
            commandline -f history-token-search-backward
        case "*"
            commandline -i '$'
    end
end

if test "$fish_key_bindings" = fish_vi_key_bindings
    bind -Minsert ! __history_previous_command
    bind -Minsert '$' __history_previous_command_arguments
else
    bind ! __history_previous_command
    bind '$' __history_previous_command_arguments
end

# History with timestamps
function history
    builtin history --show-time='%F %T ' $argv
end

function backup --argument filename
    cp $filename $filename.bak
end

# ls through eza
if command -q eza
    alias ls='eza -al --color=always --group-directories-first --icons=always'
    alias la='eza -a --color=always --group-directories-first --icons=always'
    alias ll='eza -l --color=always --group-directories-first --icons=always'
    alias lt='eza -aT --color=always --group-directories-first --icons=always'
    alias l.="eza -a | grep -e '^\.'"
end

alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias grep='grep --color=auto'
alias tarnow='tar -acf '
alias untar='tar -zxvf '
alias wget='wget -c '

# macOS (the laptop setup also uses this file): brew instead of pacman, no journald or ps f
if test (uname) = Darwin
    alias update='brew update && brew upgrade'
    alias cleanup='brew autoremove && brew cleanup'
    return
end
alias psmem='ps auxf | sort -nr -k 4'
alias psmem10='ps auxf | sort -nr -k 4 | head -10'
alias jctl='journalctl -p 3 -xb'
alias fixpacman='sudo rm /var/lib/pacman/db.lck'
alias cleanup='sudo pacman -Rns (pacman -Qtdq)'
alias update='sudo pacman -Syu'
