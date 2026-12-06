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

## Window title for time tracking

Herdr's window title is always `Herdr`, so a time tracker that reads window titles (such as [ActivityWatch](https://activitywatch.net)) can't tell local work from work on a remote machine. The `machine-title` mod sets the OS window title to `<machine>: <space>`, for example `<VPS>: handbook` for a space on a remote machine and `local: handbook` for one on this computer. `<machine>` is the name from `hc machine ls`, not the SSH host name, so name the machine something the tracker's rules can match. The title holds only the machine and space name: no terminal titles, folders or commands.

| File | Installs to | Purpose |
| --- | --- | --- |
| [`dotfiles/herdr-app/mods/machine-title/mod.json`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/herdr-app/mods/machine-title/mod.json) | `~/.config/herdr-app/mods/machine-title/` | `"place": "none"`, so Herdr doesn't dock it on its own |
| [`dotfiles/herdr-app/mods/machine-title/main.js`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/herdr-app/mods/machine-title/main.js) | `~/.config/herdr-app/mods/machine-title/` | Calls `setWindowTitle` when the shown space changes, and resets it to `Herdr` when the mod closes |

!!! note "Needs a Herdr with `setWindowTitle`"
    Check with `grep setWindowTitle ~/.config/herdr-app/herdr.d.ts`. If nothing matches, update Herdr first. Only one mod may call `setWindowTitle`, since the last call wins: check with `grep -rl setWindowTitle ~/.config/herdr-app/mods --include=main.js` before adding this one.

### Install

1. Back up the app's folder. Every later step only edits files in it:
    ```bash
    cp -a ~/.config/herdr-app ~/.config/herdr-app.backup-$(date +%Y%m%d-%H%M%S)
    ```
2. Copy the mod, `mod.json` first: with `"place": "none"` in place, Herdr won't dock the mod into the layout by itself, which can wrap the layout's root and lose its title bar settings.
    ```bash
    mkdir -p ~/.config/herdr-app/mods/machine-title
    cp dotfiles/herdr-app/mods/machine-title/mod.json ~/.config/herdr-app/mods/machine-title/
    cp dotfiles/herdr-app/mods/machine-title/main.js ~/.config/herdr-app/mods/machine-title/
    herdr-app check ~/.config/herdr-app/mods/machine-title   # "Check passed"
    ```
3. Add the mod to the layout you use. A mod only runs while it's part of the shown layout. `herdr-app status` names the layout. If it's a shipped one (`main`, `terminals`, `win98`), clone it first with `herdr-app do layout.clone '{"name":"main","as":"my-layout"}'`, because on its next start Herdr moves an edited shipped layout aside as `<name>-edited` and restores its own. A clone keeps your sizes and saved options but no longer gets Herdr's layout updates.
4. In `~/.config/herdr-app/layouts/<layout>.json`, add this 1 px block as the last child of the `work` column, after the `status` block:
    ```json
    { "id": "machine-title", "type": "block", "size": { "px": 1 }, "content": { "mod": "machine-title" } }
    ```
    The block paints the theme's `chrome` color, the same as the status bar above it, so it doesn't show. In a layout cloned from `main`, don't put it in these two places:

    - the root row: its `divider` would draw a 1 px line beside the block.
    - the sidebar: `ctrl-shift-b` hides the sidebar, a hidden mod stops running, and the title would freeze.

    Herdr picks up the change within a second; nothing needs restarting.

### Check it

```bash
herdr-app status    # "errors" lists nothing new
```

Then read the real window title, first with a remote space shown, then with a local one. It should change from `<VPS>: …` to `local: …`. The title only changes when Herdr draws a frame. An idle, unfocused window may still show the old title until something redraws it. `herdr-app shot` forces a frame.

=== "ActivityWatch"

    With ActivityWatch running, ask its server for the latest window events:

    ```bash
    curl -s "http://localhost:5600/api/0/buckets/aw-watcher-window_$(hostname)/events?limit=5" | grep -o '"title": *"[^"]*"'
    ```

    While Herdr is focused, the newest event's title is `local: <space>` or `<VPS>: <space>`.

=== "KDE Plasma (Wayland)"

    Run a one-off KWin script that prints the caption of the Herdr window to the journal, then unloads itself. It changes nothing:

    ```bash
    echo 'for (const w of workspace.windowList()) if (w.resourceClass == "herdr-app") print("HERDRCAP " + w.caption);' > /tmp/herdrcap.js
    herdr-app shot /tmp/herdr-shot.png >/dev/null      # force a frame
    since=$(date '+%F %T')
    id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/herdrcap.js herdrcap)
    qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 1
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript herdrcap
    journalctl --user --since "$since" -o cat | grep HERDRCAP   # HERDRCAP local: <space>
    ```

### Roll back

Remove the block, then the mod. With the block gone, the mod closes and the title goes back to `Herdr` by itself:

1. Delete the `machine-title` block from `~/.config/herdr-app/layouts/<layout>.json`. If you made no other layout edits since, copy that file back from the backup:
    ```bash
    cp ~/.config/herdr-app.backup-<TIME>/layouts/<layout>.json ~/.config/herdr-app/layouts/
    ```
2. Delete the mod:
    ```bash
    rm -r ~/.config/herdr-app/mods/machine-title
    ```
3. Check that `herdr-app status` shows no new errors and that the title reads `Herdr` again, using the steps above. Then delete the backup folder.

If you switched to a clone only for this mod, `herdr-app do layout.switch '{"name":"main"}'` goes back to the shipped layout; the clone stays in `layouts/` until you delete it.
