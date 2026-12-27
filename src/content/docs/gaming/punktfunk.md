---
title: "Punktfunk game streaming"
meta: "RTX 3080 10 GB · CachyOS · Plasma 6.8 Wayland"
description: "Stream to a Mac over Tailscale, and tune a game to 60 fps"
sidebar:
  label: Punktfunk streaming
---

[Punktfunk](https://docs.punktfunk.unom.io/docs) streams games and the desktop from this machine to a Mac, phones and tablets. It replaced Sunshine. This page records the host setup, the fixes it needed, and the procedure for tuning a game to a stable 60 fps over the stream.

## Setup

| Part | Value |
| --- | --- |
| Host | CachyOS, KDE Plasma 6.8 on Wayland, RTX 3080 (10 GB), i7-12700K |
| Punktfunk | 0.48, from the `[punktfunk]` pacman repo, `systemctl --user` units `punktfunk-host`, `punktfunk-web`, `punktfunk-scripting` |
| Client | MacBook Air 15" over Tailscale, stream 2880x1806 at 60 Hz, HEVC 10-bit |
| Remote access | Tailscale only, never port forwards |
| Files | [`tools/punktfunk/`](https://github.com/tahmidul612/arch-config/blob/main/tools/punktfunk/README.md) |

Games launched from the Punktfunk library run in their own headless gamescope session, not on the KDE desktop. Gamescope caps them at the stream's refresh rate (`--framerate-limit 60`) and runs in HDR, and most of the fixes below follow from that.

## Host setup

### Management API from a shell

`punktfunk-host ctl` covers pairing, devices and sessions. The rest of the host (settings, library overrides, hooks, stats) is a REST API on the management port with a bearer token:

```bash
cd ~/.config/punktfunk
tok=$(sed -n 's/^[A-Z_]*=//p' mgmt-token)
url=$(sed -n 's/^[A-Z_]*=//p' mgmt-endpoint)
curl -sk -H "Authorization: Bearer $tok" "$url/api/v1/host/settings"
```

The full spec is `/usr/share/punktfunk/openapi.json`. One console setting can also be written with `punktfunk-host settings set <id> <value>`.

### Pair a device remotely

Mac, phone and tablet clients pair with a PIN that the host shows. Tailscale counts as local, so this works from outside the house without the web console:

```bash
punktfunk-host ctl pair arm --ttl 180   # prints a 4-digit PIN for 3 minutes
```

In the client, add the host by address (`<HOST_TAILSCALE_IP>:9777`; mDNS does not cross Tailscale), choose **Pair with PIN…** and type the PIN. Check with `punktfunk-host ctl clients`.

:::why[tailscale only]
The stream itself is never port-forwarded. The one router forward, UDP 41641, belongs to Tailscale and only lets peers connect directly instead of through a relay.
:::

:::note[Direct Tailscale path]
A relayed (DERP) Tailscale path adds latency. A router forward of UDP 41641 to the host lets peers connect directly. Check from the client with `tailscale ping <host>`: it should say `via <ip>:<port>`, not `DERP`.
:::

### Restart the host with Plasma

Without this drop-in, a Plasma restart leaves the host answering but failing every session at capture. It ships with the package:

```bash
mkdir -p ~/.config/systemd/user/punktfunk-host.service.d
cp /usr/share/punktfunk/punktfunk-host-desktop-session.conf ~/.config/systemd/user/punktfunk-host.service.d/desktop-session.conf
systemctl --user daemon-reload && systemctl --user reenable punktfunk-host && systemctl --user restart punktfunk-host
```

Check: `systemctl --user show punktfunk-host -p PartOf` lists `graphical-session.target`.

### Retire Sunshine

Running Sunshine beside Punktfunk is unsupported: `punktfunk-host detect-conflicts` exits 1 while it runs. Disable every unit that starts it, then stop it.

:::caution[Order matters]
The Sunshine package's `sunshine-after-login.service` has an `ExecStopPost` that starts a helper service, and that helper starts Sunshine again. Disable the helper before stopping Sunshine. `systemctl mask` fails on a unit file in `/etc/systemd/system`, so disable it instead.
:::

Check: `pgrep sunshine` prints nothing and `punktfunk-host detect-conflicts` exits 0. After that, `PUNKTFUNK_MGMT_BIND` in `~/.config/punktfunk/host.env` can go back to the default port 47990.

## Fixes

| Symptom | Cause | Fix |
| --- | --- | --- |
| Mac two-finger scroll goes the wrong way | Trackpad scrolling arrives on the virtual **Punktfunk Touchpad**, which follows KDE's touchpad settings | Turn on natural scrolling for "Punktfunk Touchpad" (and "Punktfunk Mouse") in System Settings → Mouse & Touchpad. Keep the client's **Invert scroll direction** off, or the two flips cancel |
| An OpenGL game (Minecraft) freezes on its first frame in the stream, audio keeps playing | The library launch runs gamescope in HDR; an SDR OpenGL game on NVIDIA stops presenting there | Turn HDR off for that game only: `PUT /api/v1/library/overrides/games/<id>` with `{"hdr":false}` |
| Same game, Lutris pins a GPU (`gpu: card1`) | Lutris then forces NVIDIA PRIME render offload, meant for laptops with two GPUs | Remove the `gpu:` line from the game's Lutris YAML on a single-GPU machine |
| Quitting a Lutris game is never detected, the stream stays on the game | A Lutris `postexit_command` that starts a tray app (AntiMicroX) never returns, so Lutris waits on it | Start the tray app detached: `postexit_command: systemd-run --user --collect --quiet /usr/bin/antimicrox --tray` |
| Apps opened from the Plasma menu draw on the CPU long after gaming (Plex HTPC plays audio over a black screen) | A missed `game.exited` left the panel on `QT_QUICK_BACKEND=software`, and apps launched from the panel inherit it | `game-vram restore`, then restart the app. `game-vram-check.timer` does this within 5 minutes once no game is running |
| A GOG game that needs GOG Galaxy for online play stops at the Galaxy library | Lutris runs `GalaxyClient.exe` with no arguments, so Galaxy waits for a click on the game | Use the [`gog-stream-launch`](#start-a-gog-galaxy-game-without-a-click) prefix |
| The same game's stream ends seconds after launch, Lutris logs `return code: 255` | The last Galaxy was killed and left a lock file with its Wine PID; Wine reuses PIDs, so the new Galaxy thinks it is already running | `gog-stream-launch` deletes the stale lock before each start |

Find a library id with `punktfunk-host library` (for example `lutris:8`).

## Free VRAM when a game starts

On a 10 GB card the game takes whatever VRAM is left, so background GPU users cost frames. [`game-vram`](https://github.com/tahmidul612/arch-config/blob/main/tools/punktfunk/game-vram) frees what can go while a game runs, and Punktfunk hooks call it:

| Freed | How | Saved |
| --- | --- | --- |
| GPU containers (a local LLM or TTS server) | `docker stop`, restarted on exit; listed in `~/.config/game-vram.conf` | ~570 MiB here |
| Plasma panel | restart `plasmashell` with `QT_QUICK_BACKEND=software` through a runtime drop-in in `/run`, so a reboot always restores GPU drawing | ~450 MiB (331 MiB plus its GPU context) |

Install it and load the hooks:

```bash
install -Dm755 tools/punktfunk/game-vram ~/.local/bin/game-vram
echo 'GAME_VRAM_CONTAINERS=(<container> <container>)' > ~/.config/game-vram.conf
cp tools/punktfunk/hooks.json ~/.config/punktfunk/hooks.json
curl -sk -X PUT -H "Authorization: Bearer $tok" -H 'Content-Type: application/json' --data @tools/punktfunk/hooks.json "$url/api/v1/hooks"
install -Dm644 tools/punktfunk/game-vram-check.{service,timer} -t ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now game-vram-check.timer
```

The timer runs `game-vram check` every 5 minutes. If `free` ran more than 2 minutes ago and `punktfunk-host ctl sessions` lists no running game (or the host is down), it runs `restore`.

:::why[a missed exit]
Apps launched from the Plasma panel inherit its environment, so a panel stuck on software rendering puts every app opened from the menu on the CPU too. One missed `game.exited` left it that way for six days.
:::

Check: launch a game from the library, then `journalctl -t game-vram` shows the containers stopped and `plasmashell -> software rendering`. `pf-perf --vram` lists `plasmashell` at a few MiB.

The lock screen keeps about 200 MiB while the session is locked. That is mostly its full-screen buffers for each monitor, and switching it to software rendering would also switch KWin's own Qt Quick effects, so it stays.

## Start a GOG Galaxy game without a click

Some GOG games (No Man's Sky) need GOG Galaxy running for multiplayer, so Lutris starts Galaxy and not the game. [`gog-stream-launch`](https://github.com/tahmidul612/arch-config/blob/main/tools/punktfunk/gog-stream-launch) is a Lutris command prefix that, only in a Punktfunk session, has Galaxy start the game, makes the MangoHud overlay transparent (its log is still written), and closes Galaxy when the game exits so the stream ends too. On the desktop the game starts as before.

```bash
install -Dm755 tools/punktfunk/gog-stream-launch ~/.local/bin/gog-stream-launch
```

Then in the game's Lutris YAML (`~/.local/share/lutris/games/`), with the `gogid` from the same file:

```yaml
system:
  prefix_command: /home/<USER>/.local/bin/gog-stream-launch <GOG_ID> NMS.exe game-performance
```

Check: launch the game from the Punktfunk library. Galaxy shows briefly, then the game starts with no overlay.

## Tune a game to 60 fps

[`pf-perf`](https://github.com/tahmidul612/arch-config/blob/main/tools/punktfunk/pf-perf) records GPU use, power, VRAM and CPU every second, reads the game's real frame rate from the host's stats capture, and prints a summary. Menus load the GPU far less than play, so readings taken in a settings screen mislead.

1. Record a baseline. Ask the player to move through the busiest part of the game (traversal, crowds) and run `pf-perf 300`. Done when the summary prints with stream samples.
2. Classify the limit from the summary:
    - GPU-bound: GPU use stays at 90% or more even while fps is under 55.
    - Frame pacing: fps under 60 while GPU use sits well below 85%. Look for in-game V-Sync first. Gamescope already caps at 60, and V-Sync on top makes a frame that misses 16.7 ms wait a whole refresh.
    - VRAM-bound: VRAM within ~400 MiB of the card's total during play. Dips arrive in bursts while moving, as new areas load.
3. Apply the levers for that limit, cheapest first, one or two at a time:

    | Lever | Limit it treats |
    | --- | --- |
    | In-game V-Sync off, Reflex on | pacing |
    | `game-vram` (automatic via hooks), close browsers and music apps on the host | VRAM |
    | Texture quality down a step | VRAM |
    | Game resolution in the client's aspect ratio (16:10 for a Mac) at 1920x1200, DLSS **Quality** | GPU (effects run at output resolution) |
    | DLSS preset **Legacy** (CNN) instead of Transformer on an RTX 30 card | GPU |
    | Dynamic resolution scaling on | GPU bursts |
    | Crowd and traffic density, level of detail down a step | GPU and CPU while moving |
    | Ray-tracing object range, interiors, hair, depth of field, film grain down | GPU, VRAM |

4. Measure again with `pf-perf 300`. Done when the median fps is 59 or more and under 10% of samples are below 50, or the player accepts the remaining trade-off.

### Result: Spider-Man 2, ray-traced reflections on High

| | Before | After |
| --- | --- | --- |
| Average fps | 51 | 58 |
| Median fps | 51.5 | 59.8 |
| Samples at 58 fps or more | 16% | 79% |
| Samples under 50 fps | about half | 9% |

:::why[ray tracing stayed on]
Turning ray tracing off alone reached about 55 fps. The limit was frame pacing and a full 10 GB of VRAM, so V-Sync and resolution mattered more.
:::

What fixed it, in order of effect: V-Sync off; 1920x1200 with DLSS Quality and Dynamic resolution on; crowd and traffic density and level of detail on Medium; film grain off. Turning ray tracing off alone only reached about 55 fps, because the limit was pacing and VRAM, not ray tracing. The remaining short dips come from loading new areas with the 10 GB card full.

:::tip[HDR on a MacBook Air]
The Air's screen is not an HDR display (about 500 nits). With HDR on in a game, set **HDR max luminance** to about 500 and **paper white** between 150 and 200, or turn the client's **10-bit HDR** off for that device.
:::
