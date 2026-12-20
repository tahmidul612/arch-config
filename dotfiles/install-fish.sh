#!/usr/bin/env bash
# Install the shared fish setup for this user: Fisher plugins (fzf.fish, sponge, autopair, getopts),
# key bindings, the starship prompt config, starship/zoxide init, and on plain Arch a port of the
# CachyOS fish config (eza aliases, !! and !$, bat man pages, ...), telemetry opt-outs. Also an `ssh` wrapper that uses
# kitten ssh for the hosts in $kitten_ssh_hosts. Works on macOS too (adds Homebrew's PATH).
#   ./dotfiles/install-fish.sh            install (backs up anything it replaces)
#   ./dotfiles/install-fish.sh --dry-run  show what would change
# Packages it uses but doesn't install: fish fzf fd bat starship zoxide eza
# (macOS: brew install fish fzf fd bat starship zoxide eza).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dry=false; [[ "${1:-}" == --dry-run ]] && dry=true
ts="$(date +%Y%m%d-%H%M%S)"
G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
fish_dir="$HOME/.config/fish"

command -v fish >/dev/null || { echo "${R}fish is not installed${N}"; exit 1; }
missing=()
for c in fzf fd bat starship zoxide eza; do command -v "$c" >/dev/null || missing+=("$c"); done
((${#missing[@]})) && echo "${Y}not installed (features using them stay off):${N} ${missing[*]}"

install_file() {  # src dest [mode]
    local src="$1" dest="$2" mode="${3:-644}"
    if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then
        echo "${Y}same${N}     $dest"; return
    fi
    if $dry; then echo "${G}would install${N} $dest"; return; fi
    mkdir -p "$(dirname "$dest")"
    [[ -e "$dest" ]] && cp -a "$dest" "$dest.bak.$ts" && echo "${Y}backup${N}   $dest.bak.$ts"
    install -m "$mode" "$src" "$dest"
    echo "${G}installed${N} $dest"
}

[[ "$(uname)" == Darwin ]] && install_file "$here/fish/conf.d/00-homebrew.fish" "$fish_dir/conf.d/00-homebrew.fish"
install_file "$here/fish/conf.d/cachyos-compat.fish"            "$fish_dir/conf.d/cachyos-compat.fish"
install_file "$here/fish/conf.d/telemetry.fish"                 "$fish_dir/conf.d/telemetry.fish"
install_file "$here/fish/functions/fish_user_key_bindings.fish" "$fish_dir/functions/fish_user_key_bindings.fish"
install_file "$here/fish/functions/ssh.fish"                    "$fish_dir/functions/ssh.fish"
install_file "$here/starship/starship.toml"                     "$HOME/.config/starship.toml"
if grep -qs 'starship init' "$fish_dir/config.fish"; then
    echo "${Y}skip${N}     $fish_dir/conf.d/starship-zoxide.fish (config.fish already runs starship init)"
else
    install_file "$here/fish/conf.d/starship-zoxide.fish" "$fish_dir/conf.d/starship-zoxide.fish"
fi

# Plugins: add the shared list to fish_plugins (keeping any extra plugins this machine has), then sync.
add=()
while read -r p; do
    [[ -n "$p" ]] && ! grep -qixF "$p" "$fish_dir/fish_plugins" 2>/dev/null && add+=("$p")
done < "$here/fish/fish_plugins"
if $dry; then
    ((${#add[@]})) && echo "${G}would add plugins${N} ${add[*]}" || echo "${Y}same${N}     plugin list"
    exit 0
fi
mkdir -p "$fish_dir"
((${#add[@]})) && printf '%s\n' "${add[@]}" >> "$fish_dir/fish_plugins"
if fish -c 'functions -q fisher'; then
    fish -c 'fisher update'
else
    fish -c 'curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher update'
fi

# sponge: keep typos out of history, but only purge on exit and keep commands that once succeeded.
# Set every run: sponge's install hook writes its own defaults first.
fish -c 'set -U sponge_delay 2; set -U sponge_purge_only_on_exit true; set -U sponge_allow_previously_successful true'
fish -c 'set -q kitten_ssh_hosts' || echo "${Y}kitten ssh${N} is off until you list hosts: fish -c 'set -U kitten_ssh_hosts <HOST> ...'"
echo "${G}done${N}: open a new shell to load it."
