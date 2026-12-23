# travel-drive

Turns one external SSD into a travel drive: an encrypted APFS volume for the Mac, plus an open `Shared` volume with a Ventoy boot menu, a self-contained HTML guide and two encrypted Arch work VMs. The pages that explain it: [Travel drive](../../src/content/docs/storage/travel-drive.md) and [Travel drive: work VMs](../../src/content/docs/storage/travel-drive-vms.md).

No secrets are kept here. You type the volume's and the VMs' passwords yourself, and the VPN key only ever exists inside each VM. The drive's name (`Vault`), its model and size, and the workstation's name come from `config.env`; copy `config.env.example` to start. Git ignores `config.env`, `private-words.txt`, downloads and everything built.

## Drive

| File | Runs on | Use | Status |
| --- | --- | --- | --- |
| `config.env.example` | both | `cp config.env.example config.env`, then edit | Default |
| `prepare-ventoy.sh` | Linux | `--check <disk>`, then `sudo ./prepare-ventoy.sh <disk>`. **Erases the drive**; refuses one that isn't USB, has another model or size, is mounted or holds files | Default, once |
| `make-vault.sh` | macOS | `./make-vault.sh`: encrypted volume in the space Ventoy left free. `--rehearse diskN` tries it on a disk image | Default, once |
| `list-projects.sh` | Linux, over SSH | lists recently active repos and writes exclude lists | Default |
| `copy-projects.sh` | macOS | `./copy-projects.sh LIST`: copies repos with their history and uncommitted work; skips any already there | Default |
| `repo-state.sh` | both | `./repo-state.sh FOLDER < LIST` on both sides, then `diff`, to prove the copies match | Default |

## Boot menu (`ventoy/`, Linux)

| File | Use | Status |
| --- | --- | --- |
| `fetch-images.sh` | downloads Ventoy, CachyOS, SystemRescue, Memtest86+ and the Inter font, each checked against a pinned SHA-256 | Default |
| `build-theme.py` | writes `out/ventoy/` (28 screen sizes and `ventoy.json`); copy it to `/ventoy` on `Shared` | Default |
| `test-menu.sh` | boots the real menu in QEMU from a plain file and takes screenshots | For changes |
| `icons/` | [Lucide](https://lucide.dev) (ISC): install, rescue, memory. [Devicon](https://devicon.dev) (MIT): windows. [Simple Icons](https://simpleicons.org) (CC0): cachyos | Source |

## Guide (`guide/`, `drive/`)

| File | Use | Status |
| --- | --- | --- |
| `guide/page.html`, `style.css`, `app.js`, `assets/` | the guide's source. `{{vault}}` becomes the volume's name | Source |
| `guide/build.py` | packs them into one offline file, `StartHere.html` | Default |
| `guide/check.sh` | builds, then runs `test.py`, `nav.py` and `lines.py` in Chrome on the workstation (needs `uv`) | For changes |
| `guide/publish.sh` | macOS: runs the checks, refuses private details, copies the guide and agent files to `Shared` | Default |
| `drive/AGENTS.drive.md` | becomes `AGENTS.md` on the drive, for a coding agent helping the drive's owner | Default |

Fonts in `guide/assets/`: Inter and JetBrains Mono, subset, under the SIL Open Font License (`OFL-*.txt`). Icons there: Lucide (ISC).

## Work VMs (`vms/`)

| File | Use | Status |
| --- | --- | --- |
| `fetch.sh` | Linux: gets the Arch image and Arch Linux ARM tarball, verified. `fetch.sh installers` adds UTM and VirtualBox | Default |
| `run-build.sh` | Linux: `./run-build.sh x86_64 aarch64` builds `out/<arch>.qcow2`. `PATCH=1` only refreshes `work-setup` and the boot options in finished images | Default |
| `build.sh`, `patch.sh` | run inside the throwaway builder VM; `run-build.sh` starts them | Internal |
| `make-vbox.sh` | Linux with Docker: `./make-vbox.sh "Work VM.vdi" OUTDIR` writes the VirtualBox settings with VirtualBox's own tool | Default (Windows PCs, Intel Macs) |
| `make-utm.py` | `./make-utm.py out/aarch64.qcow2 OUTDIR` writes `Work VM.utm` | Default (Apple Silicon) |
| `test-vm.sh` | Linux: boots an image on a throwaway overlay, types keys, takes screenshots, records every packet, and runs a stand-in VPN server | For changes |
| `files/nftables.conf` | the VM's kill switch | Installed in the VM |
| `files/work-setup`, `files/work-admin` | first-start setup, and its root half | Installed in the VM |
| `files/work-update` | updates the VM, signing keys first | Installed in the VM |

Images start with the password `setup` and hold no secrets. **Delete every build copy once a VM is on the drive:** a copy made before you changed the password holds the same disk key, and still opens with `setup`.
