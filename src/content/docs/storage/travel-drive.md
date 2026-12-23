---
title: "Travel drive: one SSD for Plex, projects and rescue"
meta: "Samsung PSSD P7 1 TB · Ventoy 1.1.19 · macOS 27.2 · CachyOS"
description: "An external SSD with an encrypted volume for the Mac, and an open one with a boot menu, a guide and work VMs"
sidebar:
  label: Travel drive
---

One 1 TB external SSD that does three jobs: it holds Plex downloads and a copy of my active projects for the Mac, it starts a PC into an installer or a rescue system, and it carries a [private work desktop](/storage/travel-drive-vms/) for borrowed computers.

Files: [`tools/travel-drive/`](https://github.com/tahmidul612/arch-config/blob/main/tools/travel-drive/README.md).

## Layout

| Partition | Size | Format | Holds |
| --- | --- | --- | --- |
| `Shared` | 120 GB | exFAT, **not encrypted** | boot images, guide, app installers, work VMs |
| `VTOYEFI` | 32 MB | FAT | Ventoy's boot files; leave it alone |
| `Vault` | 880 GB | APFS, encrypted | Plex downloads, projects, private files |

| Computer | `Shared` | `Vault` |
| --- | --- | --- |
| My Mac | opens | opens by itself; the password is in the keychain |
| Another Mac | opens | asks for the password |
| Windows PC | opens | can't be opened. If Windows offers to format it, choose **Cancel** |

:::why[apfs for the private part]
The drive is used mostly on a Mac, and APFS encryption is built in: nothing to install and no separate unlock step. VeraCrypt opens on every system, but its bug tracker had open reports of lost writes on macOS, and it would need exFAT inside to be shared. In a test, a git repo copied to exFAT showed 311 false changes, because exFAT keeps no Unix permissions or symlinks. Samsung's own encryption has no Linux app that I could find.
:::

`Shared` is readable by anyone who finds the drive, so private files never go there. The VMs encrypt themselves.

## Before you start

You need a Linux machine for Ventoy, a Mac for the encrypted volume, and an **empty** SSD. On both, from a clone of this repo:

```bash
cd tools/travel-drive
cp config.env.example config.env
```

Edit `config.env`: the drive's model and size in bytes, how much space to keep for `Vault`, and the workstation's SSH name. The scripts refuse any disk that doesn't match.

## Install the boot menu

[Ventoy](https://www.ventoy.net) starts `.iso` files stored as ordinary files, so adding a system later is a copy. It has to own the first two partitions, which is why this comes first.

1. On Linux, download Ventoy and the images. Each is checked against a pinned SHA-256:

    ```bash
    ./ventoy/fetch-images.sh
    ```

2. Plug the drive in without mounting it, and find its stable name:

    ```bash
    ls -l /dev/disk/by-id/ | grep usb-
    ./prepare-ventoy.sh --check /dev/disk/by-id/usb-<DRIVE>
    ```

    Check: it prints `Disk OK` with your drive's model.

3. Install Ventoy:

    ```bash
    sudo ./prepare-ventoy.sh /dev/disk/by-id/usb-<DRIVE>
    ```

    Check: the result lists `Shared` and `VTOYEFI`, with the space for `Vault` still free.

:::danger[This erases the drive]
The script stops if it finds a single file, a filesystem it can't look inside, a mounted partition, or a disk that isn't the USB model and size in `config.env`. Read the disk name anyway.
:::

## Add the theme and images

1. Build the theme. It needs Pillow, Chrome, `rsvg-convert`, `grub-mkfont` and JetBrains Mono:

    ```bash
    ./ventoy/build-theme.py
    ```

2. Mount `Shared` and copy both parts, keeping these exact names, because `ventoy.json` ties each title, icon and warning to a path:

    ```bash
    S=/run/media/$USER/Shared
    mkdir -p "$S"/Boot/{Install,Diagnose} "$S"/{Installers,VMs}
    cp -R ventoy/out/ventoy "$S/"
    cp downloads/2-CachyOS.iso "$S/Boot/Install/"
    cp downloads/{3-SystemRescue,4-Memtest86}.iso "$S/Boot/Diagnose/"
    ```

    Check: `sha256sum` of each copy matches the file in `downloads/`.

| Image | Menu title |
| --- | --- |
| `Boot/Install/1-Windows11.iso` | Install Windows 11. The menu entry is ready; the image is one you download yourself |
| `Boot/Install/2-CachyOS.iso` | Install CachyOS Linux |
| `Boot/Diagnose/3-SystemRescue.iso` | Diagnose and rescue a PC |
| `Boot/Diagnose/4-Memtest86.iso` | Test the memory |

To see the menu without a PC, `XR=1920 YR=1080 ./ventoy/test-menu.sh fhd 1920x1080 down ret` boots it in QEMU and saves screenshots in `ventoy/test/fhd/`.

:::note[Secure Boot]
The first start on a PC with Secure Boot shows **Verification failed**. Press <kbd>Enter</kbd>, then any key within 10 seconds, then choose **Enroll key from disk**, **VTOYEFI**, `ENROLL_THIS_KEY_IN_MOKMANAGER.cer`, **Continue**, **Yes** and **Reboot**. That PC remembers it.
:::

## Create the encrypted volume

On the Mac, with the drive connected:

```bash
./make-vault.sh
```

It checks the drive, saves a copy of Ventoy's boot area in `~/Documents`, adds an APFS container in the free space, asks you for a password, and removes the unencrypted starter volume that macOS makes with a new container.

Check: it ends with `Ventoy boot code: unchanged` and `Finished. Vault is ready.`

:::caution[There is no reset]
Put the password in a password manager before you type it. Without it the volume is gone. The drive isn't a backup either: keep another copy of anything you'd miss.
:::

To try it first, attach a disk image that already has Ventoy on it and run `VAULT=Test ./make-vault.sh --rehearse diskN < password-file`, with `DRIVE_BYTES` left alone; the rehearsal reads the image's own size.

## Move Plex downloads

Plex for Mac keeps downloads in one folder and has no setting to move it, so a link points that folder at the drive.

1. Quit Plex. If you already have downloads, delete them in Plex first.
2. Make the folder and the link:

    ```bash
    P=/Volumes/Vault/Media/"Plex Downloads"
    S=~/"Library/Application Support/Plex/Plex Media Server/Sync"
    mkdir -p "$P"
    ls -la "$S"        # should say: No such file or directory
    ln -s "$P" "$S"
    ```

    If the `Sync` folder exists, move it aside before you make the link.

3. Connect the drive **before** you open Plex, then download something small.

Check: the new files appear in `/Volumes/Vault/Media/Plex Downloads`.

Delete downloads inside Plex, not in Finder, so its list stays correct.

## Copy projects

Repos come over SSH from the workstation with their full history, stashes and uncommitted work. Dependency folders that git ignores (`node_modules`, `.venv`, `target`) stay behind.

```bash
. ./config.env
ssh "$WORKSTATION" bash -s -- "$REPOS" "$WORK/excludes" 45 < list-projects.sh | tee all.txt
cut -f2 all.txt > projects.txt        # then delete the lines you don't want
./copy-projects.sh projects.txt
```

Check that the copies match the originals:

```bash
bash repo-state.sh /Volumes/Vault/Projects < projects.txt > here.txt
scp repo-state.sh projects.txt "$WORKSTATION:$WORK/"
ssh "$WORKSTATION" "cd $WORK && bash repo-state.sh ~/$REPOS < projects.txt" > there.txt
diff here.txt there.txt && echo same
```

The copy doesn't update itself. Pull before you start, push when you stop.

## Publish the guide

`StartHere.html` is a single offline page at the top of `Shared`. It has a practice boot menu made of real screenshots, the Secure Boot steps, a boot key finder and fixes for common problems.

1. Put every name, host and project that must stay private in `private-words.txt`, one per line. Git ignores that file.
2. Run `./guide/publish.sh` on the Mac.

Check: it prints `PUBLISHED`. It copies nothing if a check fails or if it finds a private word, an email address, a home path or a LAN address.

It also writes `AGENTS.md` and `CLAUDE.md` to the drive, so a coding agent started there knows which steps it may do and which belong to the owner.

## What has been tested

| Part | Tested |
| --- | --- |
| Boot menu, installers and rescue system | in QEMU, with and without Secure Boot. **Not on a real PC yet** |
| `prepare-ventoy.sh` | on a simulated USB disk, including each refusal |
| `make-vault.sh` | on the real drive and on a disk image |
| Plex, projects | on the real drive |
| Guide | in Chrome at six desktop and laptop sizes and one phone size, not in Safari |

Not built yet: the Windows 11 image, downloading more systems from the boot menu, and an encrypted project copy that Windows can open.
