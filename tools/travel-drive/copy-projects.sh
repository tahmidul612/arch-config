#!/bin/bash
# macOS: first copy of projects from the workstation to the encrypted volume. Never overwrites: skips what is already there.
# Usage: copy-projects.sh LIST    (one repo path per line, relative to REPOS; run list-projects.sh first)
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null
[ -f "$HERE/config.env" ] && . "$HERE/config.env"
# shellcheck source=config.env.example
. "$HERE/config.env.example"
D=/Volumes/$VAULT/Projects; LOG=$(mktemp -d)
[ "$(diskutil info -plist "/Volumes/$VAULT" | plutil -extract FileVault raw -)" = true ] || { echo "$VAULT is not mounted and encrypted"; exit 1; }
one() {
  local r=$1 f s l; f=$(echo "$r" | tr / _); l=$LOG/$f.log
  [ -e "$D/$r" ] && { echo "SKIP $r (already there)"; return; }
  mkdir -p "$D/.incoming/$f" "$(dirname "$D/$r")"
  # tar exits 1 when a file changed while it was read: worth a look, not a failure.
  if ssh -o BatchMode=yes "$WORKSTATION" "bash -c 'cd ~/$REPOS && [ -f ~/$WORK/excludes/$f.exclude ] && { tar --anchored --no-wildcards -X ~/$WORK/excludes/$f.exclude -cf - \"$r\"; s=\$?; [ \$s -le 1 ]; }'" 2>"$l" |
    tar -xpf - -C "$D/.incoming/$f" 2>>"$l"
  then s=ok; else echo "FAILED $r (see $l; partial copy in $D/.incoming/$f)"; return; fi
  mv "$D/.incoming/$f/$r" "$D/$r" && find "$D/.incoming/$f" -depth -type d -empty -delete
  echo "$s $r $(grep -c . "$l") messages"
}
export -f one; export D LOG WORKSTATION REPOS WORK
tr '\n' '\0' < "$1" | xargs -0 -P 4 -I{} bash -c 'one "$1"' _ {}
rmdir "$D/.incoming" 2>/dev/null; true
