# herdr-sync

Keeps the [Herdr](https://herdr.dev) app on a Mac in step with the one on a Linux computer: mods, layouts, themes, keys, settings and notes, adapted for macOS. One way: the Linux computer wins. The guide section is [Herdr: the same setup on a Mac](https://archconfig.tahmidul612.com/utilities/herdr/#the-same-setup-on-a-mac).

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `herdr-sync` | `~/.local/bin/` | see below | Default |
| `herdr-sync.service` | `~/.config/systemd/user/` | `systemctl --user enable --now herdr-sync.service` | Default |
| `config.example.json` | `~/.config/herdr-sync/config.json` | fill in the placeholders | Default |
| `linux-default-keys.json` | `~/.config/herdr-sync/` | Herdr's own Linux key bindings (app 0.1.21), to tell yours apart | Default |

Needs Python 3 on both sides (on the Mac, Apple's `/usr/bin/python3` from the Command Line Tools) and an SSH key login that works without a prompt. Nothing is installed on the Mac.

## Setup

```sh
install -Dm755 herdr-sync ~/.local/bin/herdr-sync
install -Dm644 herdr-sync.service ~/.config/systemd/user/herdr-sync.service
install -Dm644 linux-default-keys.json ~/.config/herdr-sync/linux-default-keys.json
install -Dm644 config.example.json ~/.config/herdr-sync/config.json   # then edit it
herdr-sync diff     # what would change on the Mac
herdr-sync push
systemctl --user daemon-reload && systemctl --user enable --now herdr-sync.service
```

## config.json

| Key | Meaning |
| --- | --- |
| `host` | SSH host of the Mac |
| `pc_name` | this computer's name in the Mac's `hc machine ls` |
| `mac_name` | the Mac's name in this computer's `hc machine ls` |
| `links` | mods that are symlinks into a folder both machines have (a git clone): this computer's path to the Mac's. The Mac gets a symlink too. Other symlinked mods are copied |
| `keys` | Mac key for one of your Linux keys, e.g. `"ctrl-shift-s": "cmd-alt-s"`; `null` leaves it out |
| `skip_settings`, `skip_mods` | what stays per machine |

## Undo

`systemctl --user disable --now herdr-sync.service`. Each push keeps the files it replaced on the Mac in `~/.local/state/herdr-sync/backup/<time>/` (the last 20).
