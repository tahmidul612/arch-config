# Herdr

[Herdr](https://herdr.dev) is a desktop workspace for terminals and coding agents. Its sidebar groups terminals into spaces and tabs and shows which agents are working, waiting on you, or done. Two programs make it up:

- **Herdr** (`herdr-app`): the window. It only draws terminals; quitting or updating it leaves them running.
- **herdr-core** (`hc`): a background server that owns every terminal, on this machine and on any machine you add over SSH. It is a CLI too: `hc ls`, `hc attach`, `hc run`.

!!! note "Not the Herdr TUI"
    The older [Herdr TUI](https://herdr.dev/tui/) (`herdr`, AUR `herdr-bin`) is a different program with its own server. Agents started in one don't show up in the other. This page covers the desktop app.

## Herdr and tmux

Herdr runs alongside [tmux](tmux.md); it doesn't replace it. Agents run in Herdr, and tmux keeps the SSH and plain-shell jobs. The agent parts of my tmux setup (sidebar plugin, status icons, Claude helper scripts) were removed once Herdr took over:

| Need | tmux | Herdr |
| --- | --- | --- |
| SSH or [mosh](mosh.md) in from any terminal, including a phone or another PC | auto-attach to `main`, with all windows and splits | needs the app or its phone client; from a plain terminal `hc attach <terminal>` shows one terminal, with no layout |
| Programs survive a disconnect | tmux server on the host | herdr-core on the host (needs lingering, see below) |
| Programs survive a reboot | tmux-resurrect restores the layout | the layout stays, and each lost terminal comes back as a shell in its last folder; the program itself is not rerun |
| Claude Code status | none (agents run in Herdr) | built in, no hook (see below) |

!!! warning "Don't run agents in tmux inside Herdr"
    tmux doesn't pass the status escape code through, so an agent in tmux inside a Herdr pane shows no status. Start agents in a Herdr pane directly.

## Installation

The official installer works per user and needs no root. It verifies the download's checksum and installs:

- the app to `~/.local/share/herdr-app/`, with `herdr-app` linked into `~/.local/bin`
- a launcher entry and icon under `~/.local/share/`
- `herdr-core` and `hc` into `~/.local/bin`, unless a core is already installed

```bash
curl -fsSL https://releases.herdr.dev/app/install.sh | sh
```

Running it again updates the app, and the app keeps the core current. pacman doesn't track any of this. If you prefer the AUR, `herdr-app-bin` and `herdr-core-bin` package the same binaries into `/usr/bin`. Linux needs a desktop session and Vulkan.

Open **Herdr** from the launcher. On first use it starts the core in its own transient systemd user unit (`hc-serve-*.service`), so the core keeps running after the window closes. Nothing starts at login; the core starts again the next time the app or `hc` needs it.

Check it:

```bash
hc --version              # hc 0.1.23 at the time of writing
herdr-app --version
herdr-app status          # JSON with the current space, tab and focused pane (the app must be running)
hc ls                     # every terminal the core owns
```

## Files

| Path | Purpose |
| --- | --- |
| `~/.config/herdr-app/settings.json` | App settings (font, theme, sounds, telemetry) |
| `~/.config/herdr-app/keys.json` | Key bindings; editing it stops automatic updates to the defaults |
| `~/.config/herdr-app/AGENTS.md` | The app's own guide, written for agents; the full reference for layouts, mods and settings |
| `~/.config/herdr-core/config.toml` | Core settings, e.g. `shell = ["fish"]`, `restore_screen = true` (not created by default) |
| `~/.local/state/herdr-core/default/` | Core state and logs (`core.log`, `holder.log`) |
| `$XDG_RUNTIME_DIR/herdr-core/default.sock` | The core's Unix socket; it opens no TCP port |

`hc --skill` and `herdr-app --skill` print short manuals for the CLI and the app.

### Telemetry

The app sends anonymous daily usage counts unless turned off. Check that `~/.config/herdr-app/settings.json` contains:

```json
{ "telemetry": false }
```

`DO_NOT_TRACK=1` or `HERDR_TELEMETRY=0` in the environment also turns it off. herdr-core sends nothing.

## Claude Code

Claude Code reports its status (`idle`, `working`, `blocked`, `done`) to Herdr by itself, through the OSC 7501 escape code. Nothing needs installing in `~/.claude`, and it works the same for every `CLAUDE_CONFIG_DIR` profile. A permission or trust prompt shows as `blocked`, with the reason.

Check it: start `claude` in a Herdr pane and look at its status:

```bash
hc ls        # the pane's terminal shows "status":"idle" once Claude is at its prompt
hc get t2    # "status":{"app":"claude-code","state":"idle"}  (t2 = that terminal's address)
```

The `+` in the tab bar can start Claude in a new tab, and agents can start their own sub-agents with `hc run`, which then appear in the sidebar.

Local Herdr panes don't set `KITTY_WINDOW_ID`, `TMUX` or `SSH_CONNECTION`, so the fish tmux auto-attach snippets from [tmux](tmux.md) leave them alone. They do set `DISPLAY` and `WAYLAND_DISPLAY`, so Claude can paste images and open links directly. Panes report `TERM=xterm-256color` and `TERM_PROGRAM=ghostty`, because the terminal is built on Ghostty.

## Remote machines

!!! warning "Not tested here yet"
    These steps come from the herdr-core docs and the `hc` help; I haven't added a remote machine yet.

Herdr reaches other machines over SSH, using a `Host` from `~/.ssh/config` or `user@host`:

```bash
hc machine add <HOST>     # or in the app: Settings → Machines, or "Add machine" in the sidebar
hc machine ls             # connection state; "! stops at logout" means lingering is off
hc machine login <HOST>   # when a password or host-key prompt is needed
hc machine update <HOST>  # copy the current hc there and restart its core; terminals keep running
hc machine rm <HOST>      # forget it here; its terminals keep running there
```

Adding a machine copies `hc` there and starts a core on it, which owns that machine's terminals, so they keep running while the laptop sleeps. On systemd hosts `hc` tries `loginctl enable-linger` so the core survives logout. If that is refused, run `sudo loginctl enable-linger -- <USER>` on the host.

Before using remote panes, check how they interact with `tmux-ssh-attach.fish`: that snippet starts tmux in any interactive shell with `SSH_CONNECTION` set. If remote Herdr shells have it, they would land in tmux `main`, and agents there would show no status. Check with `env | grep SSH_` in a remote pane, and if it is set, make the snippet skip shells where `HC_TERMINAL_ID` is set.
