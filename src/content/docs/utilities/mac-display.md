---
title: "Mac as a display"
description: "The MacBook's screen in a window on the desktop (OpenDisplay), driven with the desktop's keyboard and mouse (Deskflow)"
meta: "OpenDisplay 1.33.0 (fork) · Deskflow 1.27.0 · GStreamer 1.28.9 + 1.28.10 codecs · MacBook Air M5, macOS 27.2.1 · checked 2026-12-12"
---

The MacBook (Portkey) mirrors its screen into a window on the desktop (Ollivanders), pixel for pixel, and the desktop's keyboard and mouse drive it. Two separate tools do the two halves:

- [OpenDisplay](https://github.com/peetzweg/opendisplay) sends the picture. The Mac app is the sender, `od-receiver` on Linux shows it. It is open source, needs no account, and talks over one TCP connection on the LAN. Both ends run from a fork with one small patch, and the Mac runs the Debug build for its bitrate setting.
- [Deskflow](https://github.com/deskflow/deskflow) shares the keyboard, mouse and clipboard. The desktop is the server; the Mac sits off the right edge of DP-2. The same server drives the [Windows VM](/gaming/windows-vm/input/#deskflow-keyboard-and-mouse).

OpenDisplay's Linux receiver sends only pointer input back, never the keyboard ([#147](https://github.com/peetzweg/opendisplay/issues/147), [#567](https://github.com/peetzweg/opendisplay/issues/567)), and in Mirror mode not even the pointer ([#110](https://github.com/peetzweg/opendisplay/issues/110)). That is why Deskflow does the input.

Measured (Wi-Fi, Mac on battery, the setup below): 2880×1864 at 33–51 fps, decode 5–6 ms (p95 7 ms), capture to screen about 15–16 ms, receiver at about 0.75 of a CPU core.

## Firewall

The host firewall is UFW. Open the receiver's ports and Deskflow's to the LAN only, and the receiver's only on the LAN interface:

```bash
sudo ufw allow in on <LAN_IF> from <LAN_SUBNET> to any port 9000 proto tcp comment 'opendisplay'
sudo ufw allow in on <LAN_IF> from <LAN_SUBNET> to any port 9001 proto udp comment 'opendisplay cursor'
sudo ufw allow from <LAN_SUBNET> to any port 24800 proto tcp comment 'deskflow from LAN (Mac)'
```

:::why[symptom]
Without 9000 the Mac finds the receiver (mDNS on 5353 was already open) but its connection times out: the Mac app sits at "waiting for the device to connect" and the window stays black.
:::

:::why[one interface]
The receiver advertises every address the host has over mDNS, including a host-side shim into another VLAN (for containers). A Mac that picks that address reaches the receiver through the gateway's routing between VLANs instead of directly. With the rule bound to the LAN interface, only the direct address answers.
:::

Check: `nc -vz -G 3 <HOST>.local 9000` on the Mac says "succeeded", and `sudo ufw status | grep -E '9000|9001|24800'` lists the three rules.

## Host name on the LAN only

The Mac's Deskflow client dials `<HOST>.local`. Two mDNS responders on the desktop answered for that name with every address the host has, including the VLAN shim, so the Mac could connect through the gateway instead of directly. Make Avahi the only responder, on the LAN interface:

```bash
sudo sed -i 's/^#allow-interfaces=.*/allow-interfaces=eth0,wlan0/' /etc/avahi/avahi-daemon.conf
sudo mkdir -p /etc/systemd/resolved.conf.d
printf '[Resolve]\nMulticastDNS=resolve\n' | sudo tee /etc/systemd/resolved.conf.d/10-mdns-resolve-only.conf
sudo systemctl restart systemd-resolved avahi-daemon
```

:::why[resolve, not off]
systemd-resolved answered mDNS on every link by default. This host looks `.local` names up through it (`hosts: … resolve …` in `/etc/nsswitch.conf`), so `MulticastDNS=resolve` keeps those lookups working and only stops it answering for the host.
:::

If Avahi started while resolved was still answering, it lost the name and renamed itself (`Host name conflict, retrying with Ollivanders-2` in `journalctl -u avahi-daemon`); `avahi-set-host-name Ollivanders` takes it back without a restart.

Check: `dns-sd -G v4 <HOST>.local` on the Mac lists only the LAN address, and `ss -tn | grep -E ':24800|:9000 '` on the desktop shows both connections arriving on it.

## OpenDisplay: the picture

### 1. The fork

Both ends are built from a fork, [tahmidul612/opendisplay](https://github.com/tahmidul612/opendisplay). Its `local` branch is upstream's newest release tag plus four patches: receiver options for its mDNS advertisement (below) and for leaving the pointer alone ([Run it as a user service](#3-run-it-as-a-user-service-in-a-window)); on the Mac, a setting that keeps reconnecting, and recovery of a Mirror capture that stops when the Mac's display sleeps ([The Mac](#5-the-mac)). Neither upstream build is installed. On the Mac the fork builds the Debug app, which is the only build that accepts a bitrate override ([The Mac](#5-the-mac)).

```bash
git clone -o upstream https://github.com/peetzweg/opendisplay ~/Documents/repos/opendisplay
cd ~/Documents/repos/opendisplay
git remote add origin ssh://git@github.com/tahmidul612/opendisplay && git fetch origin && git switch local
cargo build --release --locked --manifest-path linux/Cargo.toml -p od-receiver
install -Dm755 linux/target/release/od-receiver ~/.local/lib/opendisplay/od-receiver
```

The binary lives in `~/.local/lib/opendisplay/`, so rebuilds need no root. The runtime dependencies are the upstream package's: `gtk4`, `gstreamer`, `gst-plugins-base`, `gst-plugins-bad`, `gst-libav`. The upstream Arch package (`opendisplay-receiver`) is not installed; this repo carries its unit file and desktop entry instead. Removing an earlier install: `sudo pacman -R opendisplay-receiver` (no `-s`: `gst-plugins-bad` and `gst-libav` must stay).

:::why[mDNS patch]
The receiver has its own mDNS responder, and it claims `<host>.local`, which avahi-daemon already owns. It loses that conflict and renames itself, so the Mac lists "Ollivanders" and "Ollivanders (2)". It also announces the host's container and VLAN-shim addresses, which the Mac can reach only through the gateway, if at all. `--mdns-host` gives the advertisement a name of its own; `--mdns-interface` keeps it on the LAN interface.
:::

### 2. NVIDIA decoding with GStreamer 1.28.10's codecs library

On GStreamer 1.28.9 (the Arch version on 2026-12-12) the NVIDIA decoder `nvh264dec` holds every frame until the next one arrives. The Mac's encoder keeps 6 reference frames, which fills GStreamer's 6-slot picture buffer, and with a full buffer GStreamer skipped its low-latency output. Each frame is then a frame late: 33 ms at 30 fps, and about a second on a still desktop, where the Mac sends one frame a second. 1.28.10 fixes it ([commit 2324e443](https://gitlab.freedesktop.org/gstreamer/gstreamer/-/commit/2324e443), "Bump without reordering even if the DPB is full").

Until Arch ships 1.28.10, build just that library and load it for the receiver alone:

```bash
cd tools/opendisplay
./build-gst-codecs.sh                         # ~/.local/lib/gst-codecs-1.28.10/
ln -s "$PWD/od-receiver" ~/.local/bin/        # wrapper: uses that library while the system one is older
```

[`od-receiver`](https://github.com/tahmidul612/arch-config/blob/main/tools/opendisplay/od-receiver) checks `pacman -Q gst-plugins-bad-libs` on each start and stops adding the library once the system has 1.28.10, so nothing breaks when the update lands; delete the wrapper and the folder then.

| Decoder | Decode median / p95 | Capture to screen | Receiver CPU |
| --- | --- | --- | --- |
| `nvh264dec`, GStreamer 1.28.9 | 34 ms / up to 1.5 s | ~23 ms, seconds when idle | low |
| `avdec_h264` (software, `--decoder avdec_h264`) | 4–8 ms / 8–16 ms | ~23 ms | ~2.5 cores |
| `nvh264dec` + 1.28.10 codecs | 5.5 ms / 7 ms | ~15.5 ms | ~0.75 core |

:::why[pinned]
Unpinned (`decodebin3`), the receiver drops a decoder that has shown nothing after 15 frames, for the rest of its run. NVDEC's CUDA start-up on the first frame sometimes takes that long, and the receiver then ran on `avdec_h264` at 2.5 cores. A decoder that stalls mid-stream is still rebuilt when pinned.
:::

Check: `journalctl --user -u od-receiver -o cat | grep stats | tail -1` shows `nvh264dec` with `dec50` around 5–6, and `grep gst-codecs /proc/$(pgrep -x od-receiver)/maps` lists the 1.28.10 library.

### 3. Run it as a user service, in a window

```bash
cp tools/opendisplay/od-receiver.service ~/.config/systemd/user/
install -Dm644 tools/opendisplay/app.opendisplay.Receiver.desktop ~/.local/share/applications/
systemctl --user daemon-reload && systemctl --user enable --now od-receiver
```

[`od-receiver.service`](https://github.com/tahmidul612/arch-config/blob/main/tools/opendisplay/od-receiver.service) starts with the graphical session and restarts the receiver if it crashes. It runs the wrapper with `--windowed --no-pointer-input --decoder nvh264dec --mdns-interface eth0 --mdns-host %H-opendisplay`. Upstream's window hides the desktop's cursor over the picture and sends clicks to the Mac as touches, which Mirror mode ignores; `--no-pointer-input` (fork) keeps the cursor and sends nothing, since Deskflow does the input. The desktop entry (OpenDisplay Receiver in the launcher) starts the service.

Check: `systemctl --user is-active od-receiver` says `active`, and `timeout 12 avahi-browse -rpt _opensidecar._tcp | grep '^=;eth0'` shows one entry, at `<host>-opendisplay.local` and the LAN address.

### 4. The window at 1:1

```bash
tools/opendisplay/kwin-rule.sh
```

[`kwin-rule.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/opendisplay/kwin-rule.sh) adds a KWin rule for `app.opendisplay.Receiver` that opens the window with a content area of exactly the stream's size in physical pixels: 2880×1864 at the monitor's 1.5 scale is 1920×1243 points, plus Breeze's 28 px title bar and 5 px borders, centred on DP-2. The rule applies only when the window opens, so it can still be moved and resized. Other panel sizes or scales: `W=… H=… SCALE=… ./kwin-rule.sh`.

:::why[physical size]
1:1 is the sharpest the picture gets, but it looks bigger than the MacBook's own screen: the Air's panel has about 224 pixels per inch, the 27" 4K monitor about 163.
:::

Check: the stats line says `streamConfig h264 2880x1864`, and text in the window has hard pixel edges, not the soft ones of a scaled picture.

### 5. The Mac

- **OpenDisplay Dev**, built from the fork; the release app is uninstalled (`/Applications/OpenDisplay.app`, its `com.peetzweg.opensidecar.mac` preferences, caches and logs). Release builds send Best at a fixed 18 Mbit/s; the Debug build reads a `bitrate` default (in Mbit/s). At 18 the Mac's encoder smears fine text while it moves; upstream measured about 5 dB better picture at 50 ([#322](https://github.com/peetzweg/opendisplay/issues/322)), and 50 is 3% of this Mac's 5 GHz link. Mirror mode, quality **Best**. Grant it Screen Recording (and Local Network) once.
- **Sparkle off** for the Dev app: it carries the release app's update feed, and an update would replace it with the release build.
- **Reconnect**: upstream reconnects a remembered receiver only in the first 12 s after the app starts. The fork's `wifiAutoConnectAlways` dials it whenever it is visible without a session, so the Mac comes back by itself after the receiver restarts (the nightly rebuild), the desktop reboots or the Mac wakes. Connect once by hand so it is remembered; a manual Disconnect forgets it again.
- **Display sleep**: when the Mac's screen turns off, macOS stops the Mirror capture ("Failed to find any displays or windows to capture"). Upstream rebuilds a stopped capture only in Extend mode, so the window kept the last frame after unlock; the fork rebuilds it in Mirror mode too, once the screen is unlocked.

```bash
# on the Mac, from the fork's clone (~/Developer/opendisplay); the first build also does xcodegen
~/path/to/arch-config/tools/opendisplay/mac-rebuild.sh --force
D=com.peetzweg.opensidecar.mac.debug
defaults write $D mode mirror; defaults write $D quality best; defaults write $D bitrate -int 50
defaults write $D SUEnableAutomaticChecks -bool false; defaults write $D SUAutomaticallyUpdate -bool false
defaults write $D wifiAutoConnectAlways -bool true
cp tools/opendisplay/org.opendisplay.dev.plist ~/Library/LaunchAgents/   # start at login
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.opendisplay.dev.plist
```

[`mac-rebuild.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/opendisplay/mac-rebuild.sh) builds the Debug configuration with optimisation on (`-O`) and signs it ad hoc with a fixed designated requirement, as upstream's `run.sh` does, so macOS keeps the Screen Recording grant across rebuilds. It signs only the outer app; `--deep` breaks Sparkle's helpers. A developer certificate doesn't work over SSH or from launchd: the login keychain is locked there (`errSecInternalComponent`).

Check: `~/Library/Logs/OpenDisplay Dev/opendisplay.log` says `encoder ready: 2880x1864 H264 50Mbps`. Then `systemctl --user stop od-receiver`, wait 20 s, start it: the Mac connects again within about 10 s.

- **System Settings → Displays**: **Default** (1440×932 points). macOS then draws the panel's own 2880×1864 pixels, and the stream goes out at that size, unscaled. With **More Space** (1710×1107) macOS draws 3420×2214, which the sender has to shrink to fit the monitor's 2160 rows.
- **AirDrop**: Contacts Only or No One. On Everyone, the Mac's Wi-Fi pauses about 75 ms twice a second and the picture hitches ([README](https://github.com/peetzweg/opendisplay#readme)).

### 6. Following upstream releases

| Where | What | When |
| --- | --- | --- |
| Desktop | [`sync-fork.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/opendisplay/sync-fork.sh) (`~/.local/bin/opendisplay-sync-fork`): on a new upstream release tag, rebase `local` onto it, push it to the fork, rebuild the receiver, restart the service | `opendisplay-fork-sync.timer`, daily 04:30 |
| Mac | `mac-rebuild.sh` (`~/.local/bin/opendisplay-dev-rebuild`): when the fork's `local` moved, rebuild and reinstall OpenDisplay Dev, relaunch it if it was running | `org.opendisplay.dev-rebuild` LaunchAgent, daily 05:15 (or at the next wake) |

Both post a notification. A rebase conflict stops the desktop script before it pushes or installs anything; resolve it by hand (`git rebase --onto <new tag> <old tag> local`), then run `opendisplay-sync-fork --force`. A failed Mac build keeps the installed app. Drop the patch once upstream has the same options, and the Dev build if upstream exposes the bitrate in release builds.

Check: `systemctl --user list-timers opendisplay-fork-sync` shows the next run, and `opendisplay-sync-fork` says `up to date (v…)`.

## Deskflow: keyboard and mouse

The host side (server, certificates, layouts) is on the VM's [Input](/gaming/windows-vm/input/#2-host-server) page. The Mac is one more client.

### 1. Install on the Mac

```bash
curl -fLO https://github.com/deskflow/deskflow/releases/download/v1.27.0/deskflow-1.27.0-macos-arm64.dmg
shasum -a 256 deskflow-1.27.0-macos-arm64.dmg   # dd21e79e566314394214906d3338c505d337af536fc580c022ee3fadffad0c97
yes | hdiutil attach -nobrowse -readonly deskflow-1.27.0-macos-arm64.dmg   # `yes` accepts the licence prompt
ditto /Volumes/Deskflow/Deskflow.app /Applications/Deskflow.app && hdiutil detach /Volumes/Deskflow
```

Same version as the Arch package on the host. There is no Homebrew cask. The app is signed and notarized (`spctl -a -vv /Applications/Deskflow.app` says "Notarized Developer ID").

### 2. Certificates

On the host, give the Mac its own identity that pins the host's existing certificate:

```bash
cd /tmp && ~/path/to/arch-config/tools/deskflow/add-client-cert.sh Portkey
ssh portkey 'mkdir -p ~/Library/Deskflow/tls && chmod 700 ~/Library/Deskflow/tls'
scp Portkey/* portkey:Library/Deskflow/tls/ && ssh portkey 'chmod 600 ~/Library/Deskflow/tls/*'
rm -r /tmp/Portkey
```

[`add-client-cert.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/deskflow/add-client-cert.sh) also appends the Mac's fingerprint to the host's `trusted-clients`, so neither side shows a trust prompt.

### 3. Settings and start at login

```bash
sed 's/<HOST>/Ollivanders/; s/<MAC>/Portkey/; s#<USER>#<MAC_USER>#' tools/deskflow/Deskflow.mac.conf > /tmp/Deskflow.conf
scp /tmp/Deskflow.conf portkey:Library/Deskflow/Deskflow.conf
scp tools/deskflow/org.deskflow.client.plist portkey:Library/LaunchAgents/
ssh portkey 'launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.deskflow.client.plist'
```

The client reaches the host as `<HOST>.local` (mDNS), so a new DHCP address doesn't break it.

### 4. Accessibility

The first start asks for **Accessibility**; until it is on, Deskflow quits right after starting. System Settings → Privacy & Security → Accessibility → Deskflow, then open Deskflow again.

Check: `ss -tn | grep 24800` on the host shows an established connection from the Mac, and the mouse crosses off DP-2's right edge.

### 5. Modifier keys

On the Mac the MX Keys' **alt/cmd** key is Command and **start/opt** is Option, matching the keycaps (`modifierAlt=Super`, `modifierSuper=Alt` under `[computer_Portkey]` in the host's `Deskflow.conf`).

Moving between the machines is by screen edge only: off DP-2's right edge to the Mac, back off the Mac's left edge. The OpenDisplay window doesn't take the pointer (`--no-pointer-input`), so the desktop's cursor stays visible over it and the Mac is reached only through the edge.

:::note[Removed: a switch key]
Until 2026-12-12 <kbd>Meta</kbd>+<kbd>D</kbd> (the MX Keys' Show Desktop key) also jumped to the Mac (`keystroke(Super+d) = switchToNextScreen`). It is gone from the layouts and from KDE's shortcuts, and <kbd>Meta</kbd>+<kbd>D</kbd> is Plasma's Peek at Desktop again.
:::

## What doesn't work, or isn't worth it

| Option | Result | Why |
| --- | --- | --- |
| USB or Thunderbolt cable to the desktop | Not possible | OpenDisplay's USB mode is for iPhones and iPads (`usbmuxd`); Mac-to-Mac cables use a Thunderbolt Bridge or macOS's own USB-C link. The desktop has no Thunderbolt or USB4 controller, and the Linux receiver speaks TCP only. Ethernet on the Mac (USB-C adapter) is the wired option: steadier, not sharper. |
| Lossless picture | Not possible | Raw 2880×1864 at 60 fps is about 3.9 Gbit/s; the protocol is H.264/HEVC 4:2:0 only, at a fixed 18 Mbit/s in the release app ([#322](https://github.com/peetzweg/opendisplay/issues/322)). |
| Steady 60 fps at full resolution | Not possible here | The Mac's hardware H.264 encoder in low-latency mode manages about 300–350 megapixels a second (measured on an M5 Pro in #322); 2880×1864 at 60 needs about 322. Fewer pixels (Fast quality, a smaller Mac resolution) reach 60, but are scaled. |
| HEVC | Not supported | The Linux receiver offers only H.264, and there is no plan or issue for HEVC. |
| AV1 | Not possible | Apple silicon decodes AV1 but has no AV1 encoder. |
| "Settle refinement" | Not set up | Debug-only too (`refineFrames`, `refineBoost`): re-sends a still picture at several times the bitrate. Worth it at 18 Mbit/s; at 50 a still picture is already sharp. |
| Keyboard through OpenDisplay | Not available | See the top of this page. |
