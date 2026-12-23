#!/usr/bin/env bash
# Fingerprint of each repo (commit, refs, uncommitted changes), to prove a copy matches. Read-only.
# Usage: repo-state.sh FOLDER < LIST    Run it on both sides, then diff the two outputs.
export GIT_OPTIONAL_LOCKS=0
h() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -c1-12; }
while read -r r; do
  [ -d "$1/$r/.git" ] || { echo "$r MISSING"; continue; }
  g=(git -c core.fileMode=true -c core.quotePath=true -C "$1/$r")
  echo "$r head=$("${g[@]}" rev-parse --short HEAD 2>&1 | tail -1)" \
    "refs=$("${g[@]}" for-each-ref --format='%(refname) %(objectname)' | LC_ALL=C sort | h)" \
    "status=$("${g[@]}" status --porcelain -uall | LC_ALL=C sort | h)" \
    "diff=$("${g[@]}" diff HEAD --no-ext-diff --no-color --full-index 2>/dev/null | h)"
done
