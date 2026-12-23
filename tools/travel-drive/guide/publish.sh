#!/bin/bash
# Check everything, then copy the guide and agent files to Shared. Nothing is copied if a check fails.
# private-words.txt (one per line, git ignores it): names, hosts and projects that must never reach the open Shared volume.
set -u; cd "$(dirname "$0")" || exit 1
# shellcheck source=/dev/null
[ -f "../config.env" ] && . "../config.env"
# shellcheck source=config.env.example
. "../config.env.example"
D=/Volumes/Shared; O=$(mktemp -d); F=("$O/StartHere.html" "$O/AGENTS.md" "$O/CLAUDE.md")
[ -f $D/ventoy/ventoy.json ] || { echo "Shared is not connected"; exit 1; }
words=$(cat ../private-words.txt 2>/dev/null | grep . | paste -sd'|' -)
strip(){ sed -E 's/data:[a-z]+\/[a-z0-9]+;base64,[A-Za-z0-9+\/=]+//g' "$1"; }
bash check.sh || { echo "NOT PUBLISHED: a check failed"; exit 1; }
cp StartHere.html "$O/"; sed "s/{{vault}}/$VAULT/g" ../drive/AGENTS.drive.md > "$O/AGENTS.md"; echo "@AGENTS.md" > "$O/CLAUDE.md"
for f in "${F[@]}"; do strip "$f" | grep -oiwE "$USER|$WORKSTATION|${words:-$USER}|/Users/[a-z]+|/home/[a-z]+|192\.168\.[0-9.]+|[a-z0-9._]+@[a-z0-9-]+\.[a-z]{2,}" | sort -u | sed "s|^|PRIVATE in ${f##*/}: |"; done | grep . && { echo "NOT PUBLISHED: private details"; exit 1; }
for f in "${F[@]}"; do n=$(basename "$f"); COPYFILE_DISABLE=1 cp -X "$f" "$D/$n" && cmp "$f" "$D/$n" || { echo "NOT PUBLISHED: copying $n failed"; exit 1; }; rm -f "$D/._$n"; done
sync; echo PUBLISHED
