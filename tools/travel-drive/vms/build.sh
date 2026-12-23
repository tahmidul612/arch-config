#!/bin/bash
# Runs as root inside a throwaway Arch live VM. Installs onto /dev/vda. ARCH = x86_64 or aarch64 comes from the kernel command line.
exec > >(tee /dev/ttyS0) 2>&1; set -euxo pipefail; trap 'echo "BUILD-FAILED line $LINENO"; sync; poweroff -f' ERR
A=$(grep -oP 'vmarch=\K\S+' /proc/cmdline); U=http://10.0.2.2:8099; M=/mnt; D=/dev/vda
systemctl stop reflector.service || true; until curl -fs $U/ >/dev/null; do sleep 1; done; timedatectl set-ntp true
printf 'Server = https://fastly.mirror.pkgbuild.com/$repo/os/$arch\nServer = https://geo.mirror.pkgbuild.com/$repo/os/$arch\n' > /etc/pacman.d/mirrorlist
sgdisk -Z -n1:0:+1G -t1:ef00 -n2:0:0 -t2:8309 $D; udevadm settle
mkfs.fat -F32 -n WORKBOOT ${D}1; printf setup | cryptsetup luksFormat --type luks2 --batch-mode --pbkdf-memory 524288 --key-file - ${D}2
printf setup | cryptsetup open --allow-discards --key-file - ${D}2 root; mkfs.ext4 -qL work /dev/mapper/root
mount /dev/mapper/root $M; mkdir $M/boot; mount -o umask=0077 ${D}1 $M/boot
P="base sudo nftables wireguard-tools networkmanager network-manager-applet zram-generator cryptsetup mkinitcpio e2fsprogs dosfstools
 xorg-server xorg-xrandr mesa lightdm lightdm-gtk-greeter xfce4-session xfwm4 xfdesktop xfce4-panel xfce4-settings xfce4-terminal xfce4-pulseaudio-plugin xfce4-whiskermenu-plugin
 thunar thunar-archive-plugin xarchiver tumbler ffmpegthumbnailer gvfs xdg-user-dirs xdg-utils pipewire pipewire-pulse wireplumber pavucontrol
 firefox mpv ristretto mousepad git github-cli restic openssh fish neovim nano htop ripgrep unzip 7zip less man-db iputils curl
 noto-fonts noto-fonts-emoji ttf-jetbrains-mono inter-font papirus-icon-theme gnome-themes-extra"
if [ $A = x86_64 ]; then
  pacman -Sy --noconfirm archlinux-keyring; pacstrap -K $M $P linux linux-lts virtualbox-guest-utils; K=/vmlinuz-linux
else
  pacman -Sy --noconfirm archlinux-keyring qemu-user-static qemu-user-static-binfmt; systemctl restart systemd-binfmt
  curl -fs $U/dl/alarm.tgz | bsdtar -xpf - -C $M
  sed -i 's/^#\?DisableSandbox.*//; s/^\[options\]/[options]\nDisableSandbox/' $M/etc/pacman.conf
  rm -f $M/etc/resolv.conf; cp -L /etc/resolv.conf $M/etc/resolv.conf
  arch-chroot $M pacman-key --init; arch-chroot $M pacman-key --populate archlinuxarm
  arch-chroot $M bash -c 'pacman -Rdd --noconfirm $(pacman -Qq | grep ^linux-firmware)'
  arch-chroot $M pacman -Syu --noconfirm --needed $P linux-aarch64 spice-vdagent; K=/Image
  arch-chroot $M userdel -r alarm; arch-chroot $M systemctl disable sshd systemd-networkd systemd-resolved || true
  sed -i '/^DisableSandbox$/d' $M/etc/pacman.conf
fi
rm -f $M/var/cache/pacman/pkg/*
for f in work-admin work-setup work-update; do curl -fs $U/files/$f -o $M/usr/local/bin/$f; chmod 755 $M/usr/local/bin/$f; done
curl -fs $U/files/nftables.conf -o $M/etc/nftables.conf; curl -fs $U/dl/wall.png -o $M/usr/share/backgrounds/work.png --create-dirs
cat > $M/root/in.sh <<'IN'
set -euxo pipefail
echo work > /etc/hostname; ln -sf /usr/share/zoneinfo/UTC /etc/localtime
sed -i 's/^#\(en_US.UTF-8\)/\1/' /etc/locale.gen; locale-gen; echo LANG=en_US.UTF-8 > /etc/locale.conf; echo KEYMAP=us > /etc/vconsole.conf
printf 'LABEL=work / ext4 rw,relatime 0 1\nLABEL=WORKBOOT /boot vfat umask=0077 0 2\n' > /etc/fstab
printf '[zram0]\nzram-size = ram / 2\n' > /etc/systemd/zram-generator.conf
mkdir -p /etc/firefox/policies; echo '{"policies":{"DisableTelemetry":true,"DisableFirefoxStudies":true,"DontCheckDefaultBrowser":true,"OverrideFirstRunPage":"","OverridePostUpdatePage":"","NoDefaultBookmarks":true}}' > /etc/firefox/policies/policies.json
mkdir -p /etc/NetworkManager/conf.d /etc/killswitch.d /etc/work /etc/systemd/system/{NetworkManager,nftables}.service.d /etc/lightdm/lightdm.conf.d
printf '[main]\ndns=none\nrc-manager=unmanaged\n[connectivity]\nenabled=false\n[keyfile]\nunmanaged-devices=interface-name:proton\n' > /etc/NetworkManager/conf.d/work.conf
# No firewall, no network.
printf '[Unit]\nRequires=nftables.service\nAfter=nftables.service\n' > /etc/systemd/system/NetworkManager.service.d/killswitch.conf
printf '[Unit]\nRefuseManualStop=yes\n[Service]\nRemainAfterExit=yes\nExecStop=\nExecStartPre=/usr/bin/mkdir -p /run/killswitch.d\n' > /etc/systemd/system/nftables.service.d/work.conf
printf '[Seat:*]\nautologin-user=work\nuser-session=xfce\n' > /etc/lightdm/lightdm.conf.d/work.conf
groupadd -rf autologin; useradd -m -G wheel,autologin -s /usr/bin/fish work; echo work:setup | chpasswd; passwd -l root
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel; echo 'work ALL=(root) NOPASSWD: /usr/local/bin/work-admin' > /etc/sudoers.d/work-setup; chmod 440 /etc/sudoers.d/*; visudo -c
sed -i 's/^MODULES=.*/MODULES=(ahci virtio_pci virtio_blk virtio_scsi virtio_gpu xhci_pci ext4)/; s/^HOOKS=.*/HOOKS=(base systemd modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)/' /etc/mkinitcpio.conf
rm -f /boot/initramfs*; mkinitcpio -P
systemctl enable nftables NetworkManager lightdm fstrim.timer systemd-timesyncd; systemctl set-default graphical.target
if [ -f /usr/lib/systemd/system/vboxservice.service ]; then systemctl enable vboxservice; fi
C=/home/work/.config; mkdir -p $C/autostart $C/xfce4/xfconf/xfce-perchannel-xml $C/fish /home/work/Downloads
printf '[Desktop Entry]\nType=Application\nName=Work VM setup\nExec=sh -c "[ -e /etc/work/ready ] || exec xfce4-terminal --geometry=64x30-0+0 --hide-menubar --title=Setup -x work-setup"\n' > $C/autostart/work-setup.desktop
printf '[Desktop Entry]\nType=Application\nName=Change VPN server\nIcon=network-vpn\nCategories=System;\nExec=xfce4-terminal -x work-setup vpn\n' > /usr/share/applications/work-vpn.desktop
printf '[Desktop Entry]\nType=Application\nName=Update this VM\nIcon=system-software-update\nCategories=System;\nExec=xfce4-terminal --hold -x work-update\n' > /usr/share/applications/work-update.desktop
cd $C/xfce4/xfconf/xfce-perchannel-xml
cat > xsettings.xml <<'X'
<?xml version="1.0"?><channel name="xsettings" version="1.0"><property name="Net" type="empty"><property name="ThemeName" type="string" value="Adwaita-dark"/><property name="IconThemeName" type="string" value="Papirus-Dark"/></property><property name="Gtk" type="empty"><property name="FontName" type="string" value="Inter 10"/><property name="MonospaceFontName" type="string" value="JetBrains Mono 10"/></property></channel>
X
cat > xfce4-screensaver.xml <<'X'
<?xml version="1.0"?><channel name="xfce4-screensaver" version="1.0"/>
X
cat > xfce4-panel.xml <<'X'
<?xml version="1.0"?><channel name="xfce4-panel" version="1.0"><property name="configver" type="int" value="2"/><property name="panels" type="array"><value type="int" value="1"/><property name="dark-mode" type="bool" value="true"/><property name="panel-1" type="empty"><property name="position" type="string" value="p=8;x=0;y=0"/><property name="position-locked" type="bool" value="true"/><property name="length" type="double" value="100"/><property name="size" type="uint" value="40"/><property name="icon-size" type="uint" value="22"/><property name="plugin-ids" type="array"><value type="int" value="1"/><value type="int" value="2"/><value type="int" value="3"/><value type="int" value="4"/><value type="int" value="5"/><value type="int" value="6"/><value type="int" value="7"/><value type="int" value="8"/><value type="int" value="9"/></property></property></property>
<property name="plugins" type="empty"><property name="plugin-1" type="string" value="whiskermenu"/><property name="plugin-2" type="string" value="launcher"><property name="items" type="array"><value type="string" value="firefox.desktop"/></property></property><property name="plugin-3" type="string" value="launcher"><property name="items" type="array"><value type="string" value="xfce4-terminal.desktop"/></property></property><property name="plugin-4" type="string" value="launcher"><property name="items" type="array"><value type="string" value="thunar.desktop"/></property></property><property name="plugin-5" type="string" value="tasklist"/><property name="plugin-6" type="string" value="separator"><property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/></property><property name="plugin-7" type="string" value="systray"/><property name="plugin-8" type="string" value="pulseaudio"/><property name="plugin-9" type="string" value="clock"/></property></channel>
X
mkdir -p $C/xfce4/terminal; printf '<?xml version="1.0"?><channel name="xfce4-terminal" version="1.0"><property name="font-name" type="string" value="JetBrains Mono 11"/><property name="color-background" type="string" value="#0a142d"/><property name="color-foreground" type="string" value="#e8efff"/></channel>' > xfce4-terminal.xml
cat > /usr/local/bin/work-wallpaper <<'X'
#!/bin/sh
sleep 2; for m in $(xrandr | awk '/ connected/{print $1}'); do xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor$m/workspace0/last-image -n -t string -s /usr/share/backgrounds/work.png; done
X
chmod 755 /usr/local/bin/work-wallpaper; printf '[Desktop Entry]\nType=Application\nName=Wallpaper\nExec=work-wallpaper\n' > $C/autostart/wallpaper.desktop
printf 'set -g fish_greeting\n' > $C/fish/config.fish
printf 'video/mp4=mpv.desktop\nvideo/x-matroska=mpv.desktop\nimage/jpeg=org.xfce.ristretto.desktop\nimage/png=org.xfce.ristretto.desktop\n' | sed '1i [Default Applications]' > $C/mimeapps.list
chown -R work:work /home/work; rm -f /etc/machine-id; touch /etc/machine-id; rm -f /etc/ssh/ssh_host_*
IN
arch-chroot $M bash /root/in.sh; rm $M/root/in.sh
rm -f $M/etc/resolv.conf; echo 'nameserver 127.0.0.1' > $M/etc/resolv.conf
u=$(blkid -s UUID -o value ${D}2); E=X64; [ $A = x86_64 ] || E=AA64
arch-chroot $M bootctl --esp-path=/boot --no-variables install; ls $M/boot/EFI/BOOT/BOOT$E.EFI $M/boot$K
mkdir -p $M/boot/loader/entries
entry(){ printf "title $2\nsort-key $3\nlinux $4\ninitrd /$5\noptions rd.luks.name=$u=root rd.luks.options=discard root=/dev/mapper/root rw quiet loglevel=3 ipv6.disable=1 console=tty0\n" > $M/boot/loader/entries/$1.conf; test -f $M/boot$4; test -f $M/boot/$5; }
if [ $A = x86_64 ]; then # LTS first: the safer choice for a VM that is rarely started
  entry lts "Work VM (LTS kernel)" 1 /vmlinuz-linux-lts initramfs-linux-lts.img; entry stable "Work VM (stable kernel)" 2 $K initramfs-linux.img
  printf 'default lts.conf\ntimeout 3\neditor no\n' > $M/boot/loader/loader.conf
else # Arch Linux ARM has no general LTS kernel
  entry stable "Work VM" 1 $K initramfs-linux.img; printf 'default stable.conf\ntimeout 0\neditor no\n' > $M/boot/loader/loader.conf
fi
ls -lh $M/boot; df -h $M $M/boot; fstrim $M; umount -R $M; cryptsetup close root; echo BUILD-OK; sync; poweroff -f
