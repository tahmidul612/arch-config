#!/bin/bash
# Makes "Work VM.vbox" with VirtualBox's own tool, in a throwaway container. Usage: make-vbox.sh DISK.vdi OUTDIR
set -eu; d=$(realpath "$1"); o=$(realpath "$2")
docker run --rm -v "$d:/in.vdi:ro" -v "$o:/out" archlinux:latest bash -c '
set -e; pacman -Sy --noconfirm --needed archlinux-keyring >/dev/null 2>&1; pacman -Su --noconfirm virtualbox virtualbox-host-dkms >/dev/null 2>&1 || pacman -Su --noconfirm virtualbox >/dev/null 2>&1
V="VBoxManage -q"; N="Work VM"; $V createvm --name "$N" --ostype ArchLinux_64 --basefolder /vm --register >/dev/null; cp /in.vdi "/vm/$N/Work VM.vdi"
$V modifyvm "$N" --firmware efi64 --memory 4096 --cpus 2 --pae on --ioapic on --rtc-use-utc on --graphicscontroller vmsvga --vram 128 --accelerate-3d off \
 --nic1 nat --nic-type1 virtio --clipboard-mode disabled --drag-and-drop disabled --audio-driver default --audio-enabled on --audio-out on --audio-in off --audio-controller hda \
 --mouse usbtablet --usb-xhci on --boot1 disk --boot2 none --boot3 none --boot4 none --vrde off --description "Encrypted Arch Linux work desktop. See StartHere.html."
$V storagectl "$N" --name SATA --add sata --portcount 1 --hostiocache on; $V storageattach "$N" --storagectl SATA --port 0 --device 0 --type hdd --medium "/vm/$N/Work VM.vdi" --nonrotational on --discard on
$V setextradata "$N" GUI/LastGuestSizeHint 1600,900
# A saved state or live snapshot would write the VM memory, with its disk key, unencrypted next to the disk.
$V setextradata "$N" GUI/RestrictedCloseActions SaveState,Detach; $V setextradata "$N" GUI/RestrictedRuntimeMachineMenuActions TakeSnapshot,SaveState,Detach
$V showvminfo "$N" | grep -iE "firmware|memory|graphics|clipboard|drag|NIC 1:|SATA|shared folders" ; cp "/vm/$N/$N.vbox" /out/; chown '"$(id -u):$(id -g)"' "/out/$N.vbox"'
