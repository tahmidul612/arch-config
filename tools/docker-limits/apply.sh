#!/usr/bin/env bash
# Cap Docker container logs and the systemd journal on a Docker Engine host.
#
#   ./apply.sh --dry-run     show what would change (no root needed if the files are readable)
#   sudo ./apply.sh          back up, merge, validate, install
#
# Limits that are already set win: only missing ones are added, and every other
# daemon.json key is kept. Nothing is restarted. Safe to run again.
#
# --root DIR works on DIR/etc instead of /etc (for testing).
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=
DRY=0

die() { echo "error: $*" >&2; exit 1; }

while (($#)); do
  case $1 in
    -n | --dry-run) DRY=1 ;;
    --root)
      [[ -n ${2:-} && -d $2 ]] || die "--root needs an existing directory"
      ROOT=$(cd "$2" && pwd)
      shift
      ;;
    -h | --help) sed -n '2,/^set -/{/^#/s/^# \{0,1\}//p}' "$0"; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

((DRY)) || [[ -n $ROOT || $EUID -eq 0 ]] || die "run with sudo, or use --dry-run"
command -v jq >/dev/null || die "jq is missing: pacman -S jq, or apt install jq"
# dockerd is in /usr/sbin, which a normal user's PATH may lack
DOCKERD=$(PATH=$PATH:/usr/sbin:/sbin command -v dockerd) || die "dockerd not found: this is for Docker Engine, not Docker Desktop"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- Docker: merge into daemon.json -----------------------------------------
# -m follows a symlinked daemon.json, so the link itself survives
DAEMON=$(readlink -m "$ROOT/etc/docker/daemon.json")
CURRENT=$TMP/current.json
MERGED=$TMP/daemon.json
docker_changed=0

if [[ -s $DAEMON ]]; then
  cat "$DAEMON" >"$CURRENT" || die "cannot read $DAEMON"
  jq -es 'length == 1 and (.[0] | type == "object")' "$CURRENT" >/dev/null || die "$DAEMON is not a JSON object; fix it first"
else
  echo '{}' >"$CURRENT"
fi

# A flag on dockerd's command line that is also in daemon.json stops the daemon from starting.
unit=
[[ -n $ROOT ]] || unit=$(systemctl cat docker.service 2>/dev/null) || true
if grep -Eq '^ExecStart=.*--log-(driver|opt)' <<<"$unit"; then
  die "docker.service sets --log-driver or --log-opt; remove the flag there first"
fi

# With log-opts but no log-driver, Docker uses json-file, so keep that driver.
driver=$(jq -r '."log-driver" // (if (."log-opts" // {}) == {} then "" else "json-file" end)' "$CURRENT")
case $driver in
  "" | local | json-file)
    # Existing values win over ours, except an unlimited max-size (-1).
    jq --arg driver "$driver" --slurpfile want "$HERE/daemon.json" '
      ."log-driver" = (if $driver == "" then $want[0]."log-driver" else $driver end)
      | ."log-opts" = ($want[0]."log-opts"
          + ((."log-opts" // {}) | if ."max-size" == "-1" then del(."max-size") else . end))
    ' "$CURRENT" >"$MERGED"
    "$DOCKERD" --validate --config-file="$MERGED" >"$TMP/validate" 2>&1 || {
      cat "$TMP/validate" >&2
      die "dockerd rejected the merged file; nothing was changed"
    }
    if jq -e --slurpfile old "$CURRENT" '. == $old[0]' "$MERGED" >/dev/null; then
      echo "ok: $DAEMON already caps logs: $(jq -c '[."log-driver", ."log-opts"]' "$MERGED")"
    else
      docker_changed=1
    fi
    ;;
  *) echo "skipped: $DAEMON uses the '$driver' log driver, which does not take these size options" ;;
esac

# --- journald: add a drop-in unless a cap is already set in /etc --------------
JOURNALD=$ROOT/etc/systemd
DROPIN=$JOURNALD/journald.conf.d/10-journal-size.conf
journal_changed=0
# grep exits 2 when one of the files is missing, even if another one matches
cap=$(grep -EHs '^[[:space:]]*SystemMaxUse[[:space:]]*=[[:space:]]*[^[:space:]]' "$JOURNALD/journald.conf" "$JOURNALD"/journald.conf.d/*.conf) || true

if [[ -z $ROOT && ! -d /run/systemd/system ]]; then
  echo "skipped: systemd is not running here, so there is no journal to cap"
elif [[ -n $cap ]]; then
  echo "ok: the journal already has a cap: $cap"
elif [[ -e $DROPIN ]]; then
  die "$DROPIN exists without SystemMaxUse; add it there by hand"
else
  journal_changed=1
fi

# --- Install -----------------------------------------------------------------
if ((docker_changed)); then
  echo "change: $DAEMON"
  diff -u --label current --label new <(jq . "$CURRENT") "$MERGED" || true
fi
if ((journal_changed)); then
  echo "change: $DROPIN (new)"
  sed 's/^/+/' "$HERE/10-journal-size.conf"
fi

if ((!docker_changed && !journal_changed)); then
  echo "Nothing to change."
  exit 0
fi
if ((DRY)); then
  echo "Dry run: nothing was written."
  exit 0
fi

if ((docker_changed)); then
  mkdir -p "$(dirname "$DAEMON")"
  mode=644
  if [[ -e $DAEMON ]]; then
    mode=$(stat -c %a "$DAEMON")
    backup=$DAEMON.bak-$(date +%Y%m%d-%H%M%S)
    cp -a "$DAEMON" "$backup"
    echo "backup: $backup"
  fi
  # Write next to the target, then rename: a full disk cannot leave half a file.
  trap 'rm -rf "$TMP" "$DAEMON.new"' EXIT
  install -m "$mode" "$MERGED" "$DAEMON.new"
  mv "$DAEMON.new" "$DAEMON"
  echo "installed: $DAEMON"
fi
if ((journal_changed)); then
  install -Dm644 "$HERE/10-journal-size.conf" "$DROPIN"
  echo "installed: $DROPIN"
fi

echo
echo "Not active yet. When it suits you:"
if ((journal_changed)); then
  echo "  sudo systemctl restart systemd-journald"
fi
if ((docker_changed)); then
  cat <<'EOF'
  sudo systemctl restart docker           # stops running containers unless live-restore is on
  docker compose up -d --force-recreate   # in each stack: existing containers keep their old log settings
EOF
fi
