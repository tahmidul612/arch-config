#!/bin/bash
# Build StartHere.html, then run every check at once in Chrome on the workstation. Exit 0 only if all pass.
set -u; cd "$(dirname "$0")" || exit 1
# shellcheck source=/dev/null
[ -f "../config.env" ] && . "../config.env"
# shellcheck source=config.env.example
. "../config.env.example"
export VAULT; H=$WORKSTATION; W=$WORK/web
python3 build.py && ssh -o BatchMode=yes $H "bash -c 'mkdir -p ~/$W/{a,b,c}'" || exit 1
for d in a b c; do scp -q -o BatchMode=yes StartHere.html test.py nav.py lines.py $H:$W/$d/ & done; wait
T=$(mktemp -d); run(){ ssh -o BatchMode=yes $H "bash -c 'cd ~/$W/$1 && rm -rf shots && uvx -q --from playwright python $2'" > "$T/$2" 2>&1; echo $? > "$T/$2.exit"; }
run a test.py & run b nav.py & run c lines.py & wait
cat "$T/test.py" "$T/nav.py"; grep -v -A99 EDGES "$T/lines.py" | grep -E '^==|^   [0-9]'
rm -rf shots; mkdir shots; scp -q -o BatchMode=yes "$H:$W/a/shots/*.png" "$H:$W/c/shots/full-*.png" shots/
bad=0; for f in test nav lines; do [ "$(cat "$T/$f.py.exit")" = 0 ] || { echo "PROBLEM: $f.py did not finish"; bad=1; }; done
grep -qE "FAIL|errors=\['|axe=\['|clipped=\['|beyond=\['|overflow=[1-9]" "$T/test.py" && { echo "PROBLEM: page test"; bad=1; }
[ "$(grep -cE '^== .* 0$' "$T/lines.py")" = 6 ] || { echo "PROBLEM: short last lines"; bad=1; }
rm -rf "$T"; [ $bad = 0 ] && echo "ALL CHECKS PASSED"; exit $bad
