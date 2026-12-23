#!/usr/bin/env bash
# Runs ON the workstation: lists repos with a commit in the last DAYS days, biggest first, as "MB<tab>path". Changes no repo.
# Writes one exclude list per repo (ignored dependency folders, worktrees) for copy-projects.sh.
# From the Mac: ssh <HOST> bash -s -- <REPOS> <WORK>/excludes 45 < list-projects.sh
set -uo pipefail
export GIT_OPTIONAL_LOCKS=0
X=$HOME/${2:?where to write the exclude lists}; DAYS=${3:-45}
cd "$HOME/${1:?folder that holds the repos}" || exit 1
mkdir -p "$X"; now=$(date +%s)
find . -maxdepth 4 \( -name node_modules -o -name .venv -o -name target -o -name .build \) -prune -o -name .git -type d -print -prune |
while read -r g; do
  r=${g%/.git}; r=${r#./}
  t=$(git -C "$r" log --all -1 --format=%ct 2>/dev/null)
  [ -n "$t" ] && [ $(( (now - t) / 86400 )) -le "$DAYS" ] || continue
  f=$X/$(echo "$r" | tr / _).exclude
  {
    # Dependency and cache folders, but only the ones git ignores.
    find "$r" -name .git -prune -o -type d \( -name node_modules -o -name .venv -o -name venv -o -name .next -o -name target \
      -o -name .build -o -name __pycache__ -o -name .pytest_cache -o -name .ruff_cache -o -name .mypy_cache -o -name .turbo \) -print -prune |
      while read -r d; do git -C "$r" check-ignore -q "${d#"$r"/}" && echo "$d"; done
    # Worktrees kept inside the repo.
    git -C "$r" worktree list --porcelain | sed -n 's/^worktree //p' | tail -n +2 |
      while read -r w; do case $w in "$PWD/$r"/*) echo "${w#"$PWD"/}";; esac; done
  } > "$f"
  printf '%s\t%s\n' "$(du -sm -X <(sed 's/[][*?\\]/\\&/g' "$f") "$r" | cut -f1)" "$r"
done | sort -rn
