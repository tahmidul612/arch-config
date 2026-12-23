#!/usr/bin/env bash
# Linux: get everything run-build.sh needs into dl/, verified. "fetch.sh installers" also gets UTM and VirtualBox for the drive.
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p dl; cd dl

arch() { # Newest monthly image, against the hash published on archlinux.org (not on the mirror)
  curl -fsSL https://archlinux.org/iso/latest/sha256sums.txt -o arch.sums
  local f sum; f=$(grep -oE 'archlinux-[0-9.]+-x86_64.iso' arch.sums | sed -n 1p); sum=$(awk -v f="$f" '$2==f{print $1}' arch.sums)
  if ! echo "$sum  arch.iso" | sha256sum -c --status 2>/dev/null; then
    curl -fL --no-progress-meter "https://geo.mirror.pkgbuild.com/iso/latest/$f" -o arch.iso
    echo "$sum  arch.iso" | sha256sum -c --status || { echo "BAD HASH $f"; return 1; }
  fi
  echo "ok $f"
}
alarm() { # Arch Linux ARM, against its build key's signature
  local u=http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz k=68B3537F39A313B3E574D06777193F152BDBE6A6 g
  g=$(mktemp -d)
  good() { local o; o=$(gpg --homedir "$g" --status-fd 1 --verify alarm.tgz.sig alarm.tgz 2>/dev/null || true); [[ $o == *VALIDSIG*$k* ]]; }
  gpg --homedir "$g" -q --keyserver hkps://keyserver.ubuntu.com --recv-keys $k
  if ! good; then
    curl -fL --no-progress-meter $u -o alarm.tgz; curl -fsSL $u.sig -o alarm.tgz.sig
    good || { echo "BAD SIGNATURE alarm.tgz"; return 1; }
  fi
  gpgconf --homedir "$g" --kill all; echo "ok alarm.tgz"
}
get() { # NAME SHA256 URL
  echo "$2  $1" | sha256sum -c --status 2>/dev/null || curl -fL --no-progress-meter "$3" -o "$1"
  echo "$2  $1" | sha256sum -c --status || { echo "BAD HASH $1"; return 1; }
  echo "ok $1"
}
P=(); arch & P+=($!); alarm & P+=($!)
if [ "${1:-}" = installers ]; then
  V=https://download.virtualbox.org/virtualbox/7.2.24/VirtualBox-7.2.24-175303
  get UTM.dmg 1a76ddcf61ab424a5ae1d1b68a16a9b2e84b748716afce905ee77740d8e86127 https://github.com/utmapp/UTM/releases/download/v5.0.9-2/UTM.dmg & P+=($!)
  get VirtualBox-Win.exe 689ce8e01977ebbc083ff2b7ba330f827d96e4a2d571738ef7882edf2a454bb5 $V-Win.exe & P+=($!)
  get VirtualBox-OSX.dmg a08f60077a0244a0444a0c6fa2cda5c62daf8cf2032477d8851025d7d56caefb $V-OSX.dmg & P+=($!)
fi
[ -f wall.png ] || magick -size 3840x2160 -define gradient:angle=155 gradient:'#0b1c4a-#050b1e' \
  \( -size 900x900 xc:none -fill '#2b62d6' -draw 'circle 450,450 450,20' \) -geometry +2650+260 -composite \
  \( -size 1200x1200 xc:none -fill '#163f9e' -draw 'circle 600,600 600,20' \) -geometry -260+1250 -composite wall.png
for p in "${P[@]}"; do wait "$p"; done
echo "Ready: run-build.sh"
