#!/usr/bin/env bash
# Keep the OpenDisplay fork's `local` branch (our patches) on top of upstream's newest release, and rebuild
# the receiver from it. Runs on the desktop from opendisplay-fork-sync.timer; `--force` rebuilds anyway.
#   repo: $OD_REPO (default ~/Documents/repos/opendisplay), remotes `upstream` (peetzweg) and `origin` (the fork)
# On a new release tag: rebase `local` onto it, push it to the fork (the Mac's rebuild pulls from there),
# build od-receiver, install it to ~/.local/lib/opendisplay/ and restart the service. A rebase conflict
# stops everything and leaves a desktop notification; nothing is pushed or installed then.
set -euo pipefail
repo=${OD_REPO:-$HOME/Documents/repos/opendisplay}
dest=$HOME/.local/lib/opendisplay
force=0; [ "${1:-}" = --force ] && force=1
note() { echo "$*"; command -v notify-send >/dev/null && notify-send -a OpenDisplay "OpenDisplay fork" "$*" || true; }

cd "$repo"
[ "$(git branch --show-current)" = local ] || { note "sync stopped: $repo is not on branch local"; exit 1; }
if ! git diff --quiet || ! git diff --cached --quiet; then note "sync stopped: uncommitted changes in $repo"; exit 1; fi
git fetch -q upstream --tags
git fetch -q origin
latest=$(git tag -l 'v*' --sort=-v:refname | head -1)
base=$(git describe --tags --abbrev=0 local)
if [ "$base" != "$latest" ]; then
  if ! git rebase -q --onto "$latest" "$base" local; then
    git rebase --abort
    note "rebase of local onto $latest conflicts; still on $base. Resolve by hand: git rebase --onto $latest $base local"
    exit 1
  fi
  git push -q --force-with-lease origin local
  note "local rebased onto $latest and pushed"
  force=1
elif [ "$(git rev-parse local)" != "$(git rev-parse origin/local 2>/dev/null)" ]; then
  git push -q --force-with-lease origin local
fi
[ $force = 1 ] || [ ! -x "$dest/od-receiver" ] || { echo "up to date ($latest)"; exit 0; }

cargo build -q --release --locked --manifest-path linux/Cargo.toml -p od-receiver
install -Dm755 linux/target/release/od-receiver "$dest/od-receiver"
systemctl --user try-restart od-receiver   # the Mac reconnects by itself
note "receiver rebuilt from $(git describe --tags local)"
