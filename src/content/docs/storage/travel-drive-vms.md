---
title: "Travel drive: work VMs"
meta: "Arch Linux · LUKS2 · nftables · UTM 5.0.9 · VirtualBox 7.2.24"
description: "Two encrypted Arch desktops that run from the drive and reach the internet only through ProtonVPN"
sidebar:
  label: Travel drive work VMs
---

A work desktop to open on someone else's computer: Xfce with Firefox, a terminal, git, restic, and photo and video apps. Its disk is encrypted, and nothing leaves it except through ProtonVPN. It runs from the unencrypted `Shared` volume of the [travel drive](/storage/travel-drive/).

Files: [`tools/travel-drive/vms/`](https://github.com/tahmidul612/arch-config/blob/main/tools/travel-drive/README.md#work-vms-vms).

| | Apple Silicon Macs | Windows PCs, Intel Macs |
| --- | --- | --- |
| Opens in | UTM | VirtualBox |
| On the drive | `VMs/apple-silicon/Work VM.utm` | `VMs/windows-pc/Work VM.vbox` |
| Kernels | stable only | LTS (default) and stable |

The two are separate computers: work in one never reaches the other, so move it with git. Arch Linux ARM has no general LTS kernel.

:::caution[Only on a computer you trust]
The VM keeps files and traffic private, but the computer it runs on can still see its screen and your typing.
:::

## How it stays private

| Risk | What stops it |
| --- | --- |
| Someone finds the drive | LUKS2 on the whole system partition. Only the boot files are readable |
| The VPN drops | [`nftables.conf`](https://github.com/tahmidul612/arch-config/blob/main/tools/travel-drive/vms/files/nftables.conf) drops everything except loopback, DHCP, the tunnel and the VPN server's own address. NetworkManager can't start without it |
| IPv6 or DNS goes around the tunnel | IPv6 is off in the kernel, and DNS is fixed to Proton's resolver inside the tunnel |
| A VPN file carries commands (`PostUp`) | `work-admin` copies only the known fields and ignores the rest |
| The computer reads the VM | clipboard, drag and drop, and shared folders are off, and there is no QEMU guest agent |
| Memory saved next to the disk | A saved state would hold the disk key. VirtualBox's save and snapshot actions are hidden, and UTM refuses to suspend a VM with an NVMe disk |
| UTM's preview picture | UTM saves the last screen as `screenshot.png` in the VM's folder. A folder of that name makes the save fail |

:::why[a file next to the app, not an import]
An `.ova` import copies the whole disk to the friend's computer. A `.vbox` file with a relative path, and a `.utm` bundle, both run straight from the drive.
:::

## Build the images

This needs a Linux machine with KVM, `qemu-full`, `xorriso`, `socat`, ImageMagick, Docker and about 30 GB free. Each image is installed by a script inside a throwaway Arch live VM, so nothing runs as root on your machine.

```bash
cd tools/travel-drive/vms
./fetch.sh installers
./run-build.sh x86_64 aarch64
```

`fetch.sh` checks the Arch image against the hash on archlinux.org and the Arch Linux ARM tarball against its build key. With `installers` it also gets UTM and VirtualBox, for the drive's `Installers` folder.

The x86 image takes a few minutes. The ARM one takes 10 minutes or more, because the builder emulates ARM.

Check: `run-build.sh` prints `BUILD-OK` for each. If it prints `BUILD-FAILED line N`, the end of `out/<arch>.log` shows the command.

:::note[Rebuilding makes an empty VM]
A new image doesn't carry over the old one's files, password or VPN. Push your work out with git first. To update a VM you already use, run `work-update` inside it.
:::

## Put them on the drive

1. Package the PC version, then copy both files to `VMs/windows-pc/`:

    ```bash
    mkdir -p out/pc
    qemu-img convert -O vdi out/x86_64.qcow2 "out/pc/Work VM.vdi"
    ./make-vbox.sh "out/pc/Work VM.vdi" out/pc
    ```

2. Copy `out/aarch64.qcow2` to the Mac and package it straight onto the drive:

    ```bash
    COPYFILE_DISABLE=1 ./make-utm.py aarch64.qcow2 /Volumes/Shared/VMs/apple-silicon
    ```

3. Compare `sha256sum` (Linux) or `shasum -a 256` (macOS) of each disk with the original.
4. Delete the build copies in `out/` and on the Mac.

:::why[delete the copies]
Changing the password inside the VM re-locks the same disk key. A copy made earlier still holds that key and still opens with the starter password.
:::

## Set up each VM once

1. Open the VM and unlock it with the starter password, `setup`.
2. Choose a new password when it asks. It becomes both the disk password and the login. Save it first: nobody can reset it.
3. Firefox opens Proton's download page. Sign in, and under **WireGuard configuration** choose Linux, pick a server and download the file.

`work-setup` notices the file, connects, shreds it, and removes its own admin rights. Web access without the VPN is open only for this step: 15 minutes at most, and never after a restart.

Check: the window says `ProtonVPN is connected.`

Afterwards, inside the VM:

| Command | Does |
| --- | --- |
| `work-setup vpn` | changes the VPN server |
| `work-setup password` | changes the password |
| `work-update` | updates everything, signing keys first, so it should still work after months unused |

Always shut the VM down from inside it, then eject the drive.

## Test a change

`test-vm.sh` boots a built image on a throwaway overlay, so the image itself never changes:

```bash
./test-vm.sh wg up            # a stand-in VPN server in Docker
./test-vm.sh start            # ARM=1 in front of each command tests the ARM image, slowly
./test-vm.sh type setup; ./test-vm.sh key ret
./test-vm.sh shot desktop.png # saved in t/
./test-vm.sh run 'nft list ruleset'
./test-vm.sh stop; ./test-vm.sh wg down
```

The root shell behind `run` is passed in from outside as a systemd credential and exists only in the test. Every packet the VM sends is recorded in `t/net.pcap`: after setup, `tcpdump -nr t/net.pcap` should show only DHCP, ARP, local IPv6 discovery from the firmware, and UDP to the VPN server.

## What has been tested

- **Both VMs:** full setup, traffic blocked with the VPN off, reconnecting after a restart, and full-screen 1080p video, all against the stand-in VPN server. The ARM one ran in UTM on an M-series Mac.
- **Not yet:** the PC version in VirtualBox itself (it was tested in QEMU), a real ProtonVPN file, and `work-update`.

## Fixes

| Problem | Fix |
| --- | --- |
| The ARM VM shows a black screen instead of the password prompt | The kernel sent its console to the serial port. The boot entry needs `console=tty0`, which `build.sh` sets |
| The VM freezes on full-screen video in UTM (`flip_done timed out`) | Use a display without `-gl`. `make-utm.py` picks `virtio-ramfb` |
| No internet in the VM | It blocks everything until the VPN connects. Wait a minute, then pick another server with `work-setup vpn` |
| VirtualBox asks what to delete when you remove the VM | Choose **Remove only**. The other choice deletes it from the drive |
| The VM won't start on a Windows PC | Virtualisation may be off in the PC's firmware settings (VT-x, AMD-V or SVM) |
