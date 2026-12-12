#!/bin/bash
# snapraid-catchup.sh: by-hand recovery when the nightly script stops with "the array is NOT fully synced".
# Run once as root so the password can't time out during a sync that takes hours:
#   sudo SELFTEST_DISK=/dev/disk/by-id/ata-<MODEL>_<SERIAL> bash snapraid-catchup.sh
# 1. Gate, read-only: SELFTEST_DISK's latest SMART self-test passed (optional; run `smartctl -t short` first),
#    and every disk in snapraid.conf is mounted, SMART PASSED, with 0 pending and 0 offline-uncorrectable sectors.
#    Any failure stops here: nothing is paused or synced.
# 2. docker pause PAUSE_CONTAINERS (unpaused again on exit), snapraid sync -h, then -p new scrub if the sync
#    exited 0, then snapraid status.
# Settings (env): SNAPRAID_CONF (/etc/snapraid.conf), SELFTEST_DISK (unset = skip), PAUSE_CONTAINERS
# ("qbittorrent"), LOG_DIR (~SUDO_USER/.logs/snapraid). Output: LOG_DIR/manual-{gate,sync,scrub,status}-DATE.txt
set -u
CONF=${SNAPRAID_CONF:-/etc/snapraid.conf}
PAUSE_CONTAINERS=${PAUSE_CONTAINERS:-qbittorrent}
LOG_DIR=${LOG_DIR:-$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)/.logs/snapraid}
DAY=$(date +%F)
mkdir -p "$LOG_DIR"
GATE="$LOG_DIR/manual-gate-$DAY.txt"

[ "$(id -u)" = 0 ] || { echo "Run as root: sudo bash $0"; exit 1; }

# mount points of the parity and data disks: "parity /mnt/snap1/snapraid.parity", "data d1 /mnt/disk1/"
mapfile -t PATHS < <(awk '$1 ~ /^([0-9]-)?parity$/ {print $2} $1 == "data" {print $3}' "$CONF")

{
  fail=0
  echo "=== gate $(date)"
  if [ -n "${SELFTEST_DISK:-}" ]; then
    echo "--- self-test log of $SELFTEST_DISK"
    smartctl -l selftest "$SELFTEST_DISK" | sed -n '/^Num/,/^# 3/p'
    smartctl -l selftest "$SELFTEST_DISK" | grep -m1 '^# 1' | grep -q 'Completed without error' \
      || { echo "STOP: latest self-test did not complete without error"; fail=1; }
  fi
  for p in "${PATHS[@]}"; do
    m=$(findmnt -no TARGET -T "$p")
    if [ -z "$m" ] || [ "$m" = / ]; then echo "STOP: $p is not on a mounted disk"; fail=1; continue; fi
    dev=$(findmnt -no SOURCE "$m")
    health=$(smartctl -H "$dev" | grep -o 'PASSED\|FAILED.*')
    attrs=$(smartctl -A "$dev" | awk '$1==5||$1==197||$1==198||$1==199 {printf "%s=%s ", $2, $10}')
    echo "--- $m $dev health=$health $attrs"
    [ "$health" = PASSED ] || { echo "STOP: $dev SMART health is not PASSED"; fail=1; }
    for id in 197 198; do
      raw=$(smartctl -A "$dev" | awk -v id=$id '$1==id {print $10}')
      [ "${raw:-0}" = 0 ] || { echo "STOP: $dev attribute $id raw value is $raw"; fail=1; }
    done
  done
  echo "=== gate result: $([ $fail = 0 ] && echo PASS || echo FAIL)"
} 2>&1 | tee "$GATE"
grep -q '^=== gate result: PASS' "$GATE" || { echo "Stopped by the gate. Nothing was paused or synced."; exit 1; }

paused=()
unpause() { for c in "${paused[@]}"; do docker unpause "$c" && echo "$c unpaused $(date)"; done; }
trap unpause EXIT
for c in $PAUSE_CONTAINERS; do
  if docker pause "$c"; then paused+=("$c"); echo "$c paused $(date)"; else echo "WARNING: could not pause $c"; fi
done

echo "=== sync started $(date)"
snapraid -c "$CONF" sync -h 2>&1 | tee "$LOG_DIR/manual-sync-$DAY.txt"
rc=${PIPESTATUS[0]}
echo "=== sync exit code $rc $(date)" | tee -a "$LOG_DIR/manual-sync-$DAY.txt"
if [ "$rc" = 0 ]; then
  echo "=== scrub started $(date)"
  snapraid -c "$CONF" -p new scrub 2>&1 | tee "$LOG_DIR/manual-scrub-$DAY.txt"
  echo "=== scrub exit code ${PIPESTATUS[0]} $(date)" | tee -a "$LOG_DIR/manual-scrub-$DAY.txt"
else
  echo "Sync did not exit cleanly, so the scrub was skipped."
fi
snapraid -c "$CONF" status 2>&1 | tee "$LOG_DIR/manual-status-$DAY.txt"
echo "=== ALL DONE $(date)"
