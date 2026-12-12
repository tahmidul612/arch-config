---
title: "Solaar"
description: "Settings for the Logitech MX Keys and MX Anywhere 3 on a Unifying receiver"
meta: "Solaar 1.1.20 · Unifying receiver RQR12.11_B0032 · checked 2026-12-12"
---

[Solaar](https://github.com/pwr-Solaar/Solaar) manages Logitech keyboards and mice on Linux: battery levels, function-key behaviour, backlight, DPI, scroll wheel, key diversion and rules. Logitech's own Options+ app is Windows and macOS only.

Here it manages one Unifying receiver (`046d:c52b`) with two devices paired to it:

| Slot | Device | Used for |
| --- | --- | --- |
| 1 | MX Anywhere 3 (mouse) | DPI 1000, free-spinning wheel, high-resolution scrolling |
| 2 | MX Keys (keyboard) | F-row sends the printed special functions, backlight off |

Solaar is **not running** in the background. It is used as a command-line tool (`solaar show`, `solaar config`) when a setting has to change, and the devices keep what they need on their own. See [Run it at login](#run-it-at-login) for when that stops being enough.

## Installation

```bash
sudo pacman -S solaar
```

The Arch package installs the program, the desktop entry and Solaar's udev rule, `/usr/lib/udev/rules.d/42-logitech-unify-permissions.rules`. The rule tags Logitech `hidraw` nodes and `/dev/uinput` with `uaccess`, so the logged-in user can talk to the receiver and Solaar's rules can send key presses without root.

Check:

```bash
solaar show | head -3          # solaar version 1.1.20, then "Unifying Receiver"
getfacl -p /dev/uinput | grep "user:$USER"     # user:<USER>:rw-
```

On Wayland `solaar show` first prints "rules cannot access modifier keys in Wayland, accessing process only works on GNOME with Solaar Gnome extension installed". That only matters for rules (none are set up here).

## Settings

Solaar stores every setting it knows in `~/.config/solaar/config.yaml`, per device, and keeps it independently on each computer. Change one with `solaar config <device> <setting> <value>`, which writes it to the device and to the file:

```bash
solaar config "MX Keys"                 # list the keyboard's settings and their current values
solaar config "MX Keys" fn-swap true
```

### MX Keys

| Setting | Value | Why |
| --- | --- | --- |
| `fn-swap` (Swap Fx function) | `true` | F1–F12 do their printed special function; hold <kbd>Fn</kbd> for plain F1–F12. |
| `backlight` | Disabled | Backlight off. |
| `multiplatform` (Set OS) | Windows | The PC layout of the keyboard. |
| `divert-keys` | all Regular | No key is handed to Solaar's rules. |

:::why[fn-swap must stay true]
The F5 key sends the keyboard's *Show Desktop* control, which reaches Linux as <kbd>Meta</kbd>+<kbd>D</kbd>. That is the Deskflow key that switches the mouse and keyboard to the Mac. With `fn-swap` false it sends plain F5 instead.
:::

The saved `fn-swap` was `false` while the keyboard itself was on `true` (2026-12-12). Nothing applied it because Solaar wasn't running, but any start of Solaar would have flipped the F-row. It is now `true` in both places.

Check:

```bash
solaar show "MX Keys" | grep 'Swap Fx'
#   Swap Fx function (saved): True
#   Swap Fx function        : True
```

The keyboard is paired to three hosts on its Easy-Switch keys: 1 is this desktop, 2 is an older pairing under the same name in capitals, 3 is a laptop. `solaar show "MX Keys"` lists them under `HOSTS INFO`.

### MX Anywhere 3

| Setting (label in `solaar show`) | Value |
| --- | --- |
| `dpi` (Sensitivity) | 1000 |
| `scroll-ratchet` (Scroll Wheel Ratcheted) | Freespinning |
| `smart-shift` (Scroll Wheel Ratchet Speed) | 1 |
| `scroll-ratchet-torque` (Scroll Wheel Ratchet Torque) | 50 |
| `hires-smooth-resolution` (Scroll Wheel Resolution) | on: high-resolution scroll events |
| `hires-smooth-invert` (Scroll Wheel Direction) | off |
| `divert-keys` | all Regular |

## Run it at login

Upstream's install guide expects distributions to start Solaar at login from `/etc/xdg/autostart/solaar.desktop` (`solaar --window=hide`). The Arch package does not ship that file.

A device forgets most settings when it is turned off or sleeps; only the host, persistent key remaps and, on some devices, `fn-swap` survive. A running Solaar puts the saved settings back each time a device comes online. Without it they come back only when you run `solaar config` again. On 2026-12-12, with no Solaar running in the background, `solaar show` found every setting on both devices matching its saved value, apart from the stale `fn-swap` above. So Solaar is not autostarted here.

Start it at login if you divert keys, add rules, or want battery notifications in the tray:

```bash
mkdir -p ~/.config/autostart
sed 's/^Exec=solaar$/Exec=solaar --window=hide/' /usr/share/applications/solaar.desktop > ~/.config/autostart/solaar.desktop
grep ^Exec ~/.config/autostart/solaar.desktop    # Exec=solaar --window=hide
```

Before doing that, run `solaar show` and check that every `(saved)` line matches the line under it: whatever is saved is what Solaar applies on its first start.

## Firmware

fwupd updates the Unifying receiver from LVFS. The receiver runs `RQR12.11_B0032`, the newest release there (published 2019-07-18). LVFS has no firmware for the MX Keys or MX Anywhere 3 over Unifying; those only update through Logi Options+ on Windows or macOS.

```bash
fwupdmgr refresh                 # LVFS metadata had never been downloaded here before 2026-12-12
fwupdmgr get-updates             # "Unifying Receiver" under "Devices with the latest available firmware version"
```

## Updating Solaar

Solaar comes from the Arch `extra` repository and updates with the system. Compare with the [upstream releases](https://github.com/pwr-Solaar/Solaar/releases):

```bash
pacman -Q solaar                                       # solaar 1.1.20-2
gh release list -R pwr-Solaar/Solaar -L 1              # 1.1.20  Latest  2026-06-28
```
