# Agent Instructions: {{vault}} travel drive

You are helping the drive's owner use this drive: guide them through `StartHere.html`, and do the steps marked **Agent** yourself.

## Read the guide

`StartHere.html` holds every procedure and the current status ("Not ready yet"). Its images are embedded, so strip them before reading:

- macOS, Linux: `sed -E 's/data:[a-z]+\/[a-z0-9]+;base64,[A-Za-z0-9+\/=]+//g' StartHere.html | sed -n '/<main/,/<\/main>/p'`
- PowerShell: `(Get-Content -Raw StartHere.html) -replace 'data:[a-z]+/[a-z0-9]+;base64,[A-Za-z0-9+/=]+',''`

## Identify the drive first

Disk numbers change between connections. Look it up each time, and match all of: Samsung PSSD P7, about 1 TB, partitions `Shared`, `VTOYEFI` and (on a Mac) an APFS container holding `{{vault}}`.

| On | Command |
| --- | --- |
| macOS | `diskutil list external physical` |
| Windows | `Get-Disk`, then `Get-Partition -DiskNumber <n>` |
| Linux, SystemRescue | `lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL` |

## Who does what

| Task | Agent | Owner |
| --- | --- | --- |
| Unlock `{{vault}}` | Check `/Volumes/{{vault}}` is mounted | Types the password |
| Plex on the owner's Mac | Check that `~/Library/Application Support/Plex/Plex Media Server/Sync` links to `/Volumes/{{vault}}/Media/Plex Downloads` | Downloads and deletes inside Plex |
| Start a PC | Find the PC's make, look up its boot key, check BitLocker with `manage-bde -status C:` | Confirms they hold the recovery key, restarts, presses the keys |
| Approve the key (Secure Boot) | Read out one step at a time, waiting for each | Presses the keys |
| Check a PC | Explain the output they read or paste | Runs the commands in SystemRescue |
| Install a system | Help tell the disks apart by model and size | Chooses the disk |
| Add or update a boot image | All of it, below | Supplies the Windows image and licence |
| Install UTM or VirtualBox | From `Installers/`, after the computer's owner agrees | Approves the install |
| Set up a work VM | Read out the guide's "Set up each work desktop once" | Types the new password, signs in to Proton inside the VM |
| Use a work VM | Open `VMs/apple-silicon/Work VM.utm` or `VMs/windows-pc/Work VM.vbox` in place | Unlocks it, and shuts it down from inside |
| Eject on a Mac | Quit Plex, then `diskutil eject "$(diskutil info -plist /Volumes/Shared \| plutil -extract ParentWholeDisk raw -)"` | Unplugs |

## Add or update a boot image

1. Get the image and its published SHA-256 from the maker's own site. Done when the two match.
2. Check `Shared` has room for it: an update needs space for old and new together.
3. Copy it to `Boot/` under a temporary name ending in `.part`. On a Mac use `COPYFILE_DISABLE=1 cp -X`. Done when the copy's SHA-256 matches too.
4. Rename it to its final name. `ventoy/ventoy.json` ties each menu title, icon and warning to an exact path, so an update takes the old file's name. Windows 11 goes to `Boot/Install/1-Windows11.iso`, which is already set up.
5. For a brand new image, add its path to `menu_alias`, `menu_class` and `menu_tip`. Done when `python3 -m json.tool ventoy/ventoy.json` passes.
6. Tell the owner the guide needs updating. It is built elsewhere, so edits made here are overwritten.

## Work VMs

- Two separate encrypted Arch Linux VMs. A change in one never reaches the other.
- Everything inside is blocked except the VPN. The commands inside are `work-setup vpn`, `work-setup password` and `work-update`.
- Keep the clipboard, shared folders and guest control off, and keep the UTM disk on NVMe and VirtualBox's close settings as they are. They stop saved states, which would write the disk key to the open `Shared` space. The folder `Work VM.utm/screenshot.png` stops UTM saving a picture of the screen, so leave it there.
- Run them from the drive. A copy or export left on a computer still holds the owner's encrypted work.
- In VirtualBox, "Remove only" takes a VM off the list. "Delete all files" erases it from the drive.

## Limits

- The partition layout is final. Keep every disk command read-only; formatting, resizing, repairing and `diskutil` erase or partition verbs stay with the owner.
- `VTOYEFI` belongs to Ventoy: leave it exactly as it is.
- Passwords and recovery keys are typed by the owner, straight into the computer. Keep them out of chat, commands and files.
- `Shared` is readable by anyone holding the drive. Private files, names and addresses go in `{{vault}}`.
- On a borrowed computer, ask before changing anything on that computer.
- The boot menu has been tested on virtual PCs only. Treat a first boot on real hardware as a test, and note what happened.
