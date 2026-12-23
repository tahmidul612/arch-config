#!/bin/bash
# macOS: create the encrypted APFS volume (VAULT) in the free space after Ventoy's partitions.
# Leaves Shared and VTOYEFI alone. You type the new password when macOS asks.
# Usage: make-vault.sh                                  the connected drive
#        make-vault.sh --rehearse diskN < password      an attached disk image, to try it first
set -euo pipefail
die() { echo "STOPPED: $*" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null
[ -f "$HERE/config.env" ] && . "$HERE/config.env"
# shellcheck source=config.env.example
. "$HERE/config.env.example"
val() { diskutil info -plist "$1" | plutil -extract "$2" raw - 2>/dev/null; }
ROOT=sudo; SIZE=$DRIVE_BYTES; BACKUP="$HOME/Documents/travel-drive-boot-area.bin"; PASS=(-passprompt)
if [ "${1:-}" = --rehearse ]; then DISK=$2; ROOT=; SIZE=$(val "$DISK" TotalSize); BACKUP=$PWD/rehearse-backup.bin; PASS=(-stdinpassphrase)
else
  part=$(val /Volumes/Shared ParentWholeDisk) || die "Shared is not mounted. Is the SSD plugged in?"
  DISK=$part
  [ "$(val "$DISK" Internal)" = false ] || die "$DISK is an internal disk."
fi
[ "$(val "$DISK" TotalSize)" = "$SIZE" ] || die "$DISK is not the expected $SIZE-byte drive."
[ "$(val "${DISK}s1" VolumeName)" = Shared ] || die "partition 1 is not Shared."
[ "$(val "${DISK}s2" VolumeName)" = VTOYEFI ] || die "partition 2 is not VTOYEFI."
! diskutil info "${DISK}s3" >/dev/null 2>&1 || die "a third partition already exists; nothing changed."
[ ! -e "/Volumes/$VAULT" ] || die "/Volumes/$VAULT already exists."
offs() { for n in 1 2; do val "${DISK}s$n" PartitionMapPartitionOffset; val "${DISK}s$n" TotalSize; done; }
before=$(offs)
echo "Saving Ventoy's boot area (first 1 MB) to $BACKUP"
[ -z "$ROOT" ] || echo "macOS may ask for your Mac login password."
$ROOT dd if="/dev/r$DISK" bs=1m count=1 2>/dev/null > "$BACKUP" || true
[ "$(stat -f %z "$BACKUP")" = 1048576 ] || die "could not read the boot area; nothing changed."
diskutil addPartition "${DISK}s2" APFS VaultSetup 0
[ "$(offs)" = "$before" ] || die "partition 1 or 2 moved. Stop here and check the drive."
C=$(val "${DISK}s3" APFSContainerReference) || die "no APFS container found."
[ "$(val "${C}s1" VolumeName)" = VaultSetup ] || die "unexpected volume in the new container."
echo; echo "Now choose the password for $VAULT. Keep a copy in your password manager: without it the data is gone."
tries=0
until diskutil apfs addVolume "$C" APFS "$VAULT" "${PASS[@]}"; do
  tries=$((tries+1)); [ $tries -lt 3 ] || die "$VAULT was not created. Nothing else on the drive is affected."
  echo "That did not work (the two passwords may not have matched). Try again."
done
[ "$(val "/Volumes/$VAULT" FileVault)" = true ] || die "$VAULT is not encrypted. Do not use it."
# Remove the empty, unencrypted starter volume macOS made with the container.
diskutil apfs deleteVolume "${C}s1"
$ROOT dd if="/dev/r$DISK" bs=1m count=1 2>/dev/null > "$BACKUP.after"
python3 - "$BACKUP" "$BACKUP.after" <<'P'
import sys
a,b=(open(f,'rb').read() for f in sys.argv[1:])
code=a[:440]==b[:440]; core=a[34*512:]==b[34*512:]
print("Ventoy boot code:", "unchanged" if code and core else f"CHANGED (sector 0 ok={code}, core ok={core}). PCs may not start from it; the saved copy shows what it was.")
P
echo "Finished. $VAULT is ready."
