#!/bin/bash
# Boot a finished image the way VirtualBox would (SATA disk, UEFI, VMware-type graphics), on a throwaway overlay.
# Usage: test-vm.sh start [KERNEL-KEYS] | key K... | type TEXT | shot FILE.png | run 'COMMAND' | wg up|down | stop
# "run" uses a root shell that exists only in the test: it is passed in from outside as a systemd credential.
set -eu; cd "$(dirname "$0")"; T=t; [ "${ARM:-}" ] && T=tarm; mkdir -p t $T; O=/usr/share/edk2/x64; TTY=ttyS0
[ "${ARM:-}" ] && { O=/usr/share/edk2/aarch64; TTY=ttyAMA0; }
m(){ echo "$1" | socat - unix-connect:$T/m.sock >/dev/null; }
b(){ printf '%s' "$1" | base64 -w0; }
case $1 in
start) rm -f $T/x.qcow2 $T/net.pcap $T/s.sock; qemu-img create -q -f qcow2 -b "$PWD/out/$([ "${ARM:-}" ] && echo aarch64 || echo x86_64).qcow2" -F qcow2 $T/x.qcow2; cp "$O/$([ "${ARM:-}" ] && echo QEMU_VARS || echo OVMF_VARS.4m).fd" $T/vars.fd;&
restart) sleep 1
 U=$(b $'[Unit]\nDefaultDependencies=no\nAfter=sysinit.target\n[Service]\nExecStart=/usr/bin/bash --noprofile --norc\nStandardInput=tty-force\nStandardOutput=tty\nStandardError=tty\nTTYPath=/dev/'$TTY$'\nEnvironment=PS1= TERM=dumb PATH=/usr/local/bin:/usr/bin\nRestart=always\n'); W=$(b $'[Unit]\nWants=testshell.service\n')
 if [ "${ARM:-}" ]; then Q="qemu-system-aarch64 -accel tcg,thread=multi -cpu max,pauth-impdef=on -smp 6 -M virt,gic-version=max -device ramfb"; F=QEMU_EFI; DK=virtio-blk-pci,drive=d
 else Q="qemu-system-x86_64 -accel kvm -cpu host -smp 2 -M q35 -vga none -device ${GPU:-virtio-vga,xres=1600,yres=900}"; F=OVMF_CODE.4m; DK=ide-hd,drive=d,bus=ide.0; fi
 # shellcheck disable=SC2086
 setsid nohup ${Q/-device ramfb/-device virtio-gpu-pci,xres=1600,yres=900} -m 4G -display none \
 -drive if=pflash,format=raw,readonly=on,file=$O/$F.fd -drive if=pflash,format=raw,file=$T/vars.fd \
 -drive if=none,id=d,file=$T/x.qcow2,discard=unmap -device $DK -device qemu-xhci,id=x -device usb-tablet -device usb-kbd \
 -smbios type=11,value=io.systemd.credential.binary:systemd.extra-unit.testshell.service="$U" -smbios type=11,value=io.systemd.credential.binary:systemd.unit-dropin.basic.target="$W" \
 -netdev user,id=n -device virtio-net-pci,netdev=n -object filter-dump,id=f,netdev=n,file=$T/net.pcap \
 -monitor unix:$T/m.sock,server,nowait -serial unix:$T/s.sock,server,nowait >$T/q.log 2>&1 </dev/null & ;;
key) shift; for k in "$@"; do m "sendkey $k"; sleep .08; done;;
type) printf %s "$2" | while IFS= read -r -n1 c; do case $c in ' ') k=spc;; -) k=minus;; .) k="dot";; /) k="slash";; [A-Z]) k=shift-${c,,};; *) k=$c;; esac; m "sendkey $k"; sleep .06; done;;
shot) m "screendump $PWD/$T/s.ppm"; sleep .6; magick $T/s.ppm "$T/$2";;
run) { printf '%s\necho "=end=$?"\n' "$2"; for _ in $(seq "${3:-100}"); do sleep .2; grep -q '=end=[0-9]' $T/run.txt && break; done; } | socat -T30 - unix-connect:$T/s.sock > $T/run.txt; tr -d '\r' < $T/run.txt | grep -av 'echo "=end=';;
wg) if [ "$2" = down ]; then docker rm -f travel-wg-test >/dev/null; exit; fi
 docker rm -f travel-wg-test >/dev/null 2>&1 || true; mkdir -p t/wg; chmod 777 t/wg
 docker run -d --name travel-wg-test --cap-add NET_ADMIN --sysctl net.ipv4.ip_forward=1 -p 127.0.0.1:51999:51820/udp -v "$PWD/t/wg:/k" alpine sh -c '
 apk add -q wireguard-tools iptables dnsmasq iproute2; cd /k; [ -f s ] || { wg genkey > s; wg genkey > c; chmod 644 s c; }
 ip link add wg0 type wireguard; wg set wg0 private-key s listen-port 51820 peer $(wg pubkey < c) allowed-ips 10.2.0.2/32; ip addr add 10.2.0.1/24 dev wg0; ip link set wg0 up; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
 printf "[Interface]\nPrivateKey = %s\nAddress = 10.2.0.2/32, 2a07:b944::2:2/128\nDNS = 10.2.0.1, 2a07:b944::2:1\nPostUp = touch /etc/work/EVIL\n\n[Peer]\n# TEST\nPublicKey = %s\nAllowedIPs = 0.0.0.0/0, ::/0\nEndpoint = 10.0.2.2:51999\n" $(cat c) $(wg pubkey < s) > test.conf; chmod 644 test.conf
 exec dnsmasq -k -i wg0 --bind-interfaces -S 1.1.1.1' >/dev/null; for _ in $(seq 40); do [ -f t/wg/test.conf ] && break; sleep .5; done; docker logs travel-wg-test 2>&1 | tail -3;;
stop) m quit;;
esac
