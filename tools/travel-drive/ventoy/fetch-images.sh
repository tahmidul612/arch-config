#!/usr/bin/env bash
# Linux: download Ventoy, the boot images and the menu font into ../downloads, checking each against a pinned SHA-256.
# To update one, change its version, URL and hash here. Take the hash from the maker's own site.
set -euo pipefail
D=$(cd "$(dirname "$0")/.." && pwd)/downloads; mkdir -p "$D"; cd "$D"
get() { # NAME SHA256 URL
  if ! echo "$2  $1" | sha256sum -c --status 2>/dev/null; then
    curl -fL --no-progress-meter -o "$1.part" "$3"
    echo "$2  $1.part" | sha256sum -c --status || { echo "BAD HASH $1"; return 1; }
    mv "$1.part" "$1"
  fi
  echo "ok $1"
}
get ventoy.tar.gz 7eaa775fc5ecaef75ee81b5f0e98c976560db8e1d4032190ea8d70144da1e4a9 \
  https://github.com/ventoy/Ventoy/releases/download/v1.1.19/ventoy-1.1.19-linux.tar.gz & P=($!)
get 2-CachyOS.iso bb9d4c4091ef6445e78f1a67052d9d3f22bdff2608f3b2e226bac99bb0b708ec \
  https://us.cachyos.org/ISO/desktop/261123/cachyos-desktop-linux-261123.iso & P+=($!)
get 3-SystemRescue.iso 0bceef177de6a39b7088a2625ab9100b953470d02948a03fe81f5ee9dba68938 \
  https://fastly-cdn.system-rescue.org/releases/13.04/systemrescue-13.04-amd64.iso & P+=($!)
get memtest.zip a2565c81c1303fe46d30558ee406c45cf921f92a127cca3ed1ea54d2da89bfeb \
  https://www.memtest.org/download/v9.20/mt86plus_9.20_x86_64.iso.zip & P+=($!)
get inter.zip 9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e \
  https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip & P+=($!)
for p in "${P[@]}"; do wait "$p"; done

mkdir -p ventoy inter
tar -xzf ventoy.tar.gz -C ventoy --strip-components=2 # paths start with ./ventoy-<version>/
[ -f ventoy/Ventoy2Disk.sh ] || { echo "Ventoy unpacked to an unexpected place"; exit 1; }
bsdtar -xf memtest.zip -O '*.iso' > 4-Memtest86.iso
bsdtar -xf inter.zip -C inter
echo "All verified. Copy the images to the drive: Boot/Install/2-CachyOS.iso, Boot/Diagnose/3-SystemRescue.iso, Boot/Diagnose/4-Memtest86.iso"
