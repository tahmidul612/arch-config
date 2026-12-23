#!/bin/bash
# On the workstation: builds out/x86_64.qcow2 and out/aarch64.qcow2 in two throwaway VMs. Usage: run-build.sh [x86_64] [aarch64]
# PATCH=1 run-build.sh ... keeps the finished images and only puts the current files/work-setup into them (patch.sh).
R=build.sh; [ -z "${PATCH:-}" ] || R=patch.sh; set -eu; cd "$(dirname "$0")"; mkdir -p out live; I=dl/arch.iso
[ -f live/vmlinuz-linux ] || xorriso -osirrox on -indev $I -extract /arch/boot/x86_64 live >/dev/null 2>&1; chmod -R u+w live
u=$(blkid -s UUID -o value $I); python3 -m http.server 8099 --bind 127.0.0.1 >/dev/null 2>&1 & S=$!; J=(); trap 'kill $S' EXIT
for a in "${@:-x86_64}"; do [ -n "${PATCH:-}" ] || { rm -f out/$a.qcow2; qemu-img create -q -f qcow2 out/$a.qcow2 64G; }
 timeout 3000 qemu-system-x86_64 -accel kvm -cpu host -smp 8 -m 8G -display none -serial file:out/$a.log -monitor none -kernel live/vmlinuz-linux -initrd live/initramfs-linux.img \
 -append "archisobasedir=arch archisosearchuuid=$u console=ttyS0 script=http://10.0.2.2:8099/$R vmarch=$a cow_spacesize=3G" -drive file=$I,media=cdrom,readonly=on \
 -drive file=out/$a.qcow2,if=virtio,discard=unmap,detect-zeroes=unmap -nic user,model=virtio & J+=($!); done
wait "${J[@]}" || true; for a in "${@:-x86_64}"; do grep -aE '^BUILD-(OK|FAILED)' out/$a.log || echo "$a: no result"; ls -lh out/$a.qcow2; done
