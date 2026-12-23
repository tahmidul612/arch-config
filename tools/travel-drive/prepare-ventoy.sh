#!/usr/bin/env bash
# Linux: erase an EMPTY travel drive and install Ventoy, leaving VAULT_MIB free for the encrypted volume.
# Usage: prepare-ventoy.sh --check /dev/disk/by-id/usb-...    look only
#        sudo ./prepare-ventoy.sh /dev/disk/by-id/usb-...     erase and install
# It refuses a disk that isn't USB, has another model or size, is mounted, or holds any file.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
die() { echo "STOPPED, nothing erased: $*" >&2; exit 1; }
# shellcheck source=/dev/null
[ -f "$HERE/config.env" ] && . "$HERE/config.env"
# shellcheck source=config.env.example
. "$HERE/config.env.example"
VENTOY=${VENTOY:-$HERE/downloads/ventoy}

CHECK=; [ "${1:-}" = --check ] && { CHECK=1; shift; }
DISK=$(readlink -f "${1:?which disk? Give its /dev/disk/by-id/usb-... path}")
[ -b "$DISK" ] || die "$DISK is not a disk"
get() { lsblk -bdno "$1" "$DISK" | xargs; }
[ "$(get TYPE)" = disk ] || die "$DISK is a partition; give the whole disk"
[ "$(get TRAN)" = usb ] || die "not a USB disk ($(get TRAN))"
[ "$(get MODEL)" = "$DRIVE_MODEL" ] || die "model is '$(get MODEL)', expected '$DRIVE_MODEL'"
[ "$(get SIZE)" = "$DRIVE_BYTES" ] || die "size is $(get SIZE), expected $DRIVE_BYTES"
[ -z "$(lsblk -nro MOUNTPOINTS "$DISK" | tr -d '[:space:]')" ] || die "it is mounted; eject it first and leave it plugged in"
echo "Disk OK: $DISK, $(get MODEL), $(get SIZE) bytes"
[ -z "$CHECK" ] || { lsblk -o NAME,SIZE,FSTYPE,LABEL "$DISK"; exit 0; }
[ "$(id -u)" = 0 ] || die "run with sudo"
[ -f "$VENTOY/Ventoy2Disk.sh" ] || die "no Ventoy in $VENTOY; run ventoy/fetch-images.sh first"

# Look inside every filesystem. One this script can't read may hold data, so that stops it too.
M=$(mktemp -d)
while read -r name type; do
  case $type in
    '') continue ;;
    vfat|exfat|ext4|ntfs|btrfs|xfs) ;;
    *) die "/dev/$name holds '$type', which this script can't look inside" ;;
  esac
  mount -o ro "/dev/$name" "$M" || die "cannot read /dev/$name"
  files=$(find "$M" -type f ! -name '._*' ! -name .DS_Store ! -path "$M/.Spotlight-V100/*" ! -path "$M/.fseventsd/*" \
    ! -path "$M/.Trashes/*" ! -path "$M/System Volume Information/*" -print | sed -n 1,5p)
  umount "$M"
  [ -z "$files" ] || die "/dev/$name still holds files, for example:
$files"
done < <(lsblk -nro NAME,FSTYPE "$DISK")
rmdir "$M"

echo "The drive is empty. Installing Ventoy..."
cd "$VENTOY"
# -g GPT, -s Secure Boot support, -r space kept free at the end, -L label of the open partition
printf 'y\ny\n' | sh ./Ventoy2Disk.sh -i -g -s -r "$VAULT_MIB" -L Shared "$DISK"
partprobe "$DISK" || true
udevadm settle
echo; echo "=== Result"
sgdisk -v "$DISK" | tail -3
lsblk -o NAME,SIZE,FSTYPE,LABEL "$DISK"
