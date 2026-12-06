#!/usr/bin/env bash
# Set up git's SSH allowed-signers file so `git log --show-signature` can verify SSH-signed commits.
# Builds ~/.config/git/allowed_signers from the global user.signingkey (inline key or .pub path),
# one line per email: the global user.email plus any extra emails given as arguments
# (e.g. the GitHub noreply address a repo commits under). Then sets gpg.ssh.allowedSignersFile.
#   ./dotfiles/install-git-signers.sh [EMAIL...]            install (keeps existing lines, backs up)
#   ./dotfiles/install-git-signers.sh --dry-run [EMAIL...]  show what would change
# Safe to re-run: lines already present are left alone.
set -euo pipefail
dry=false; [[ "${1:-}" == --dry-run ]] && { dry=true; shift; }
G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
die() { echo "${R}error${N}    $*" >&2; exit 1; }

# The public key: user.signingkey holds either the key itself ("ssh-ed25519 AAAA...", optionally
# prefixed "key::") or a path to the .pub file. Only public keys are read.
raw="$(git config --global user.signingkey)" || die "git config --global user.signingkey is not set"
raw="${raw#key::}"
if [[ "$raw" == ssh-* || "$raw" == ecdsa-* || "$raw" == sk-* ]]; then
    key="$raw"
else
    path="${raw/#\~/$HOME}"
    [[ "$path" == *.pub ]] || die "user.signingkey is a path but not a .pub file: $raw"
    [[ -f "$path" ]] || die "signing key file not found: $path"
    key="$(<"$path")"
fi
key="$(awk '{print $1, $2}' <<<"$key")"   # type + base64, drop the comment
[[ "$key" =~ ^[a-z0-9@.-]+\ [A-Za-z0-9+/=]+$ ]] || die "user.signingkey does not look like an SSH public key"

emails=()
primary="$(git config --global user.email)" || die "git config --global user.email is not set"
for e in "$primary" "$@"; do
    [[ " ${emails[*]} " == *" $e "* ]] || emails+=("$e")
done

file="${XDG_CONFIG_HOME:-$HOME/.config}/git/allowed_signers"
missing=()
for e in "${emails[@]}"; do
    line="$e namespaces=\"git\" $key"
    if [[ -f "$file" ]] && grep -qxF "$line" "$file"; then
        echo "${Y}same${N}     $e"
    else
        missing+=("$line")
    fi
done

if ((${#missing[@]})); then
    if $dry; then
        for l in "${missing[@]}"; do echo "${G}would add${N} ${l%% *}"; done
    else
        mkdir -p "$(dirname "$file")"
        if [[ -s "$file" ]]; then
            bak="$file.bak.$(date +%Y%m%d-%H%M%S)"
            cp -a "$file" "$bak" && echo "${Y}backup${N}   $bak"
        fi
        printf '%s\n' "${missing[@]}" >>"$file"
        chmod 644 "$file"
        for l in "${missing[@]}"; do echo "${G}added${N}    ${l%% *}"; done
    fi
fi

current="$(git config --global gpg.ssh.allowedSignersFile || true)"
if [[ "$current" == "$file" ]]; then
    echo "${Y}same${N}     gpg.ssh.allowedSignersFile = $file"
elif $dry; then
    echo "${G}would set${N} gpg.ssh.allowedSignersFile = $file${current:+ (was $current)}"
else
    git config --global gpg.ssh.allowedSignersFile "$file"
    echo "${G}set${N}      gpg.ssh.allowedSignersFile = $file${current:+ (was $current)}"
fi
