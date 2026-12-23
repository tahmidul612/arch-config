#!/usr/bin/env bash
# Take the rollback snapshot for a full upgrade, before paru changes anything.
#
# snap-pac already snapshots every transaction, but with the "number" cleanup
# algorithm: an upgrade that builds 20+ AUR packages creates two snapshots per
# package, and cleanup then deletes the pre-upgrade one within the hour. This one
# has no cleanup algorithm, so only a person deletes it.
#
# Usage: snapshot.sh <workdir>    (upgrade.sh start runs it inside the session)
# Writes the snapshot number to <workdir>/rollback-snapshot.
# Exit: 0 taken, or snapper has no root config here; 90 failed, do not upgrade.
set -uo pipefail

WORKDIR=${1:?usage: snapshot.sh <workdir>}
OUT="$WORKDIR/rollback-snapshot"
DESC="sysupgrade rollback point"
rm -f "$OUT"

if ! command -v snapper >/dev/null 2>&1 || [ ! -f /etc/snapper/configs/root ]; then
  echo "SNAPSHOT_SKIPPED no snapper root config on this machine"
  exit 0
fi

# Used space is slow to compute (minutes on a busy filesystem), so leave it out.
older=$(sudo snapper -c root --csvout list --disable-used-space --columns number,date,description 2>/dev/null | grep -F "$DESC")

n=$(sudo snapper -c root create --print-number --description "$DESC $(date +%F)")
if ! [[ "$n" =~ ^[0-9]+$ ]]; then
  echo "SNAPSHOT_FAILED snapper returned '${n}' - upgrade not started"
  exit 90
fi
echo "$n" > "$OUT"
echo "SNAPSHOT_TAKEN $n (kept until deleted by hand)"
if [ -n "$older" ]; then
  echo "SNAPSHOT_OLDER still kept from earlier upgrades:"
  echo "$older" | tee "$WORKDIR/older-rollback-snapshots"
fi
exit 0
