#!/bin/bash
# Runs in the builder VM: puts the current files/work-setup and boot options into a finished image that still has the starter password.
set -eE; exec >/dev/ttyS0 2>&1; trap 'echo "BUILD-FAILED line $LINENO"; sync; poweroff -f' ERR
until curl -fs http://10.0.2.2:8099/ >/dev/null; do sleep 1; done
printf setup | cryptsetup open --allow-discards --key-file - /dev/vda2 root; mount /dev/mapper/root /mnt
curl -fsS http://10.0.2.2:8099/files/work-setup -o /mnt/usr/local/bin/work-setup; chmod 755 /mnt/usr/local/bin/work-setup; ls -l /mnt/usr/local/bin; sha256sum /mnt/usr/local/bin/*
mount /dev/vda1 /mnt/boot; sed -i '/^options/{/console=tty0/!s/$/ console=tty0/}' /mnt/boot/loader/entries/*.conf; grep -H ^options /mnt/boot/loader/entries/*.conf
umount -R /mnt; cryptsetup close root; echo BUILD-OK; sync; poweroff -f
