#!/usr/bin/env bash
# Boot the real Ventoy menu with the built theme in QEMU, from a plain file. No USB drive involved.
# Usage: test-menu.sh NAME GFXMODE [keys...]    e.g. XR=1920 YR=1080 ./test-menu.sh fhd 1920x1080 down down ret
# Screenshots: test/NAME/0.png, then one per key. Dummy files stand in for the big images.
set -eu
H=$(cd "$(dirname "$0")" && pwd); V=$H/../downloads/ventoy; W=$H/test/${1:?name}; MODE=${2:?mode}; NAME=$1; shift 2
rm -rf "${W:?}"; mkdir -p "$W"; cd "$W"
P1=2048; S1=$((400*2048)); P2=$((P1+S1)); TOTAL=$((P2+65536+2048))
truncate -s $((TOTAL*512)) d.img; truncate -s $((S1*512)) p1.img
parted -a none -s d.img mklabel gpt unit s mkpart Ventoy ntfs $P1 $((P2-1)) mkpart VTOYEFI fat16 $P2 $((P2+65535)) set 2 msftdata on
mkfs.vfat -F32 -n SHARED p1.img >/dev/null
cp -R "$H/out/ventoy" v; sed -i "s/\"gfxmode\": \"max\"/\"gfxmode\": \"$MODE\"/" v/ventoy.json
[ -z "${NOTHEME:-}" ] || python3 -c 'import json;d=json.load(open("v/ventoy.json"));d["theme"]={"gfxmode":d["theme"]["gfxmode"]};json.dump(d,open("v/ventoy.json","w"))'
mkdir -p Boot/Install Boot/Diagnose
for f in Install/1-Windows11 Install/2-CachyOS Diagnose/3-SystemRescue; do head -c 1000000 /dev/zero > Boot/$f.iso; done
cp "$H/../downloads/4-Memtest86.iso" Boot/Diagnose/4-Memtest86.iso
mmd -i p1.img ::/ventoy; mcopy -s -i p1.img v/* ::/ventoy/; mcopy -s -i p1.img Boot ::/
dd if=p1.img of=d.img bs=1M seek=1 conv=notrunc,sparse status=none
dd if="$V/boot/boot.img" of=d.img bs=1 count=446 conv=notrunc status=none
printf '\x22' | dd of=d.img bs=1 seek=92 conv=notrunc status=none
xz -dc "$V/boot/core.img.xz" | dd of=d.img bs=512 count=2014 seek=34 iflag=fullblock conv=notrunc status=none
printf '\x23' | dd of=d.img bs=1 seek=17908 conv=notrunc status=none
xz -dc "$V/ventoy/ventoy.disk.img.xz" | dd of=d.img bs=512 seek=$P2 iflag=fullblock conv=notrunc status=none
head -c 16 /dev/urandom | dd of=d.img bs=1 seek=384 conv=notrunc status=none
head -c 4 /dev/urandom | dd of=d.img bs=1 seek=440 conv=notrunc status=none
rm -rf p1.img v Boot; cp /usr/share/edk2/x64/OVMF_VARS.4m.fd vars.fd
timeout 55 qemu-system-x86_64 -name "$NAME" -accel kvm -cpu host -m 2G -smp 2 -M q35 -display none -vga none \
 -device "${GPU:-VGA,vgamem_mb=${VRAM:-64},edid=on,xres=${XR:-1920},yres=${YR:-1080}}" -nic none \
 -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd -drive if=pflash,format=raw,file=vars.fd \
 -device qemu-xhci -drive if=none,id=u,format=raw,file=d.img -device usb-storage,drive=u,bootindex=0 \
 -monitor unix:m.sock,server,nowait >/dev/null 2>q.log &
Q=$!; q(){ echo "$1" | socat - unix-connect:m.sock >/dev/null; }
shot(){ q "screendump $W/$1.ppm"; sleep .7; magick "$1.ppm" "$1.png"; rm -f "$1.ppm"; }
T0=$(date +%s%N); C=0
while [ "$C" -lt 1500 ] && [ $(( ($(date +%s%N)-T0)/1000000000 )) -lt 40 ]; do sleep 1; shot 0; C=$(magick 0.png -format %k info:); done
echo "menu visible after $(( ($(date +%s%N)-T0)/1000000 )) ms"; sleep 1; shot 0; n=1
for k in "$@"; do q "sendkey $k"; sleep 2.5; shot $n; n=$((n+1)); done
q quit || true; wait $Q || true; rm -f d.img; magick identify ./*.png
