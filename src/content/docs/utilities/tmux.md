---
title: "tmux"
description: "Terminal sessions that survive a closed window or a dropped SSH link"
---

[tmux](https://github.com/tmux/tmux) is a terminal multiplexer. It splits one terminal into windows and panes, and keeps sessions running after you close the terminal or lose an SSH connection. It replaced byobu here: byobu is a wrapper around tmux, and plain tmux with one config does the same job with fewer layers.

The same config runs on my laptop (Portkey) and my home desktop (Ollivanders), which I SSH into from the laptop. It keeps tmux's **default bindings** (prefix <kbd>Ctrl</kbd>+<kbd>B</kbd>), so any tmux tutorial applies as-is, and adds:

- a searchable cheatsheet on <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>?</kbd>
- comfortable nesting over SSH (<kbd>F12</kbd>), auto-attach on SSH login, and a different accent colour per machine
- sessions that survive reboots

Coding agents run in [Herdr](/utilities/herdr/) instead, which tracks their status by itself. tmux keeps the SSH, nesting and plain-shell jobs.

## Installation

```bash
sudo pacman -S tmux fzf git
paru -S sesh-bin          # optional: project/session picker on Ctrl-b S (uses zoxide)
```

On macOS: `brew install tmux fzf git` (see [macOS terminal](/utilities/macos-terminal/)).

:::caution[Coming from byobu]
tmux is installed as a *dependency* of byobu. Mark it explicit before removing byobu, or `pacman -Rns` takes tmux with it:

```bash
sudo pacman -D --asexplicit tmux
sudo pacman -Rns byobu
rm -rf ~/.config/byobu
```
:::

Then install the config from this repository and install the plugins:

```bash
./dotfiles/install-tmux.sh --dry-run   # preview
./dotfiles/install-tmux.sh             # copies config, cheatsheet and fish snippets (backs up old files)
tmux kill-server                       # only if an old (e.g. byobu) server is running; ends its sessions
tmux new -s main                       # first start clones TPM
# inside tmux: Ctrl-b I                # installs plugins; fingers runs an install wizard
```

:::note[Coming from the agent setup]
Earlier versions of this config shipped an agent sidebar plugin and Claude Code helper scripts. On a machine that still has them, remove the leftovers, then reload (<kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>R</kbd>) and press <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>Alt</kbd>+<kbd>U</kbd> so TPM deletes the unlisted plugin:

```bash
rm -f ~/.config/tmux/bin/xclip ~/.config/tmux/bin/claude-browser ~/.config/fish/conf.d/clip-shim.fish
rmdir ~/.config/tmux/bin
claude plugin uninstall tmux-agent-sidebar@hiroppy   # in each Claude profile that has it
```

Also drop `env.BROWSER` from Claude's `settings.json` if it points at `claude-browser`, and any `@sidebar_*` lines from `local.conf`.
:::

## Files

| File | Installed to | Purpose |
| --- | --- | --- |
| [`dotfiles/tmux/tmux.conf`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/tmux/tmux.conf) | `~/.config/tmux/` | The config |
| `dotfiles/tmux/cheatsheet.tsv` | `~/.config/tmux/` | Curated cheatsheet entries, including plugin keys |
| `dotfiles/tmux/cheatsheet.sh` | `~/.config/tmux/` | fzf viewer for the cheatsheet plus live bindings |
| `dotfiles/fish/conf.d/tmux-ssh-attach.fish` | `~/.config/fish/conf.d/` | Auto-attach on interactive SSH login |
| `dotfiles/fish/conf.d/tmux-kitty-attach.fish` | `~/.config/fish/conf.d/` | Auto-attach in every new local kitty window |
| `dotfiles/fish/functions/tmux-help.fish` | `~/.config/fish/functions/` | `tmux-help` opens the cheatsheet outside tmux |
| *(not in the repo)* `local.conf` | `~/.config/tmux/` | Per-machine overrides, see below |

### Per-machine settings

`tmux.conf` sources `~/.config/tmux/local.conf` if it exists. Use it for anything that differs between machines, for example:

```sh
set -g @accent "#82aaff"                       # status-bar accent
set -g pane-active-border-style "fg=#82aaff"
set -g popup-border-style "fg=#82aaff"
```

Plugins live in `~/.tmux/plugins/`, managed by [TPM](https://github.com/tmux-plugins/tpm).

## Learning the keys

<kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>?</kbd> opens a searchable cheatsheet in a popup. It shows tmux's defaults, the extras below, every plugin's keys (including keys *inside* hint mode, which tmux itself doesn't know about), and the live bindings of the running server. Type to filter, e.g. `split`, `fingers`, `copy`. Outside tmux, run `tmux-help`.

The extras on top of the defaults:

| Keys | Action |
| --- | --- |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>?</kbd> | Cheatsheet (search) |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>R</kbd> | Reload `tmux.conf` |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>|</kbd> / <kbd>-</kbd> | Split left/right / top/bottom in the current directory |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>Shift</kbd>+<kbd>S</kbd> | Session and project picker (sesh, or plain fzf without it) |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>Shift</kbd>+<kbd>P</kbd> | Toggle a scratch terminal popup that keeps its state |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>Shift</kbd>+<kbd>F</kbd> | Hint-copy paths, URLs, hashes and IPs (tmux-fingers) |
| <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>Ctrl</kbd>+<kbd>S</kbd> / <kbd>Ctrl</kbd>+<kbd>R</kbd> | Save / restore sessions now (tmux-resurrect) |
| <kbd>F12</kbd> | Laptop only: turn the outer tmux off for a nested remote tmux |

tmux 3.8 also has native floating panes: <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>*</kbd> opens one, <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>@</kbd> toggles a pane between floating and tiled, <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>G</kbd> moves it.

## SSH and nesting

- **Local auto-attach.** Every new kitty window or tab gets its own tmux session: it reattaches the most recently used detached session (say, one left over after closing kitty), otherwise starts a new one (`main` if none exist). It never joins a session another window is already showing. It is skipped inside tmux and over SSH. To get a plain kitty shell: `NOTMUX=1 kitty`, or detach with <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>D</kbd>.
- **Auto-attach.** Interactive SSH logins run `tmux new -A -s main`. Non-interactive `ssh host cmd`, scp, scripts and [Herdr](/utilities/herdr/) terminals (`HC_TERMINAL_ID`) are left alone. To skip it: `ssh -t host 'NOTMUX=1 fish'`. Detaching (<kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>D</kbd>) drops you to a normal shell on the host.
- **Nesting.** On the laptop, <kbd>F12</kbd> turns the local tmux off: its status bar shows `OFF` and every key, including <kbd>Ctrl</kbd>+<kbd>B</kbd>, goes to the remote tmux. <kbd>F12</kbd> again turns it back on. Only a locally started tmux binds <kbd>F12</kbd>, so you can't switch off both layers by accident.
- **Which host am I on?** The host name is in the status bar, in that machine's accent colour (set in `local.conf`).
- **Clipboard.** Copying in copy mode (or from a TUI app) on the remote goes through OSC 52 to kitty, and lands in the local clipboard.

:::note[Mosh]
[Mosh](/utilities/mosh/) can't pass extended keys or kitty graphics. Over mosh, use <kbd>Ctrl</kbd>+<kbd>J</kbd> instead of <kbd>Shift</kbd>+<kbd>Enter</kbd> in TUI apps, and yazi shows no image previews. Plain `ssh` (or `kitten ssh`) supports both.
:::

## Usage

```bash
tmux new -A -s work       # attach to "work", creating it if missing
tmux ls                   # list sessions
tmux kill-session -t work
tmux new -d -s upgrade 'paru -Syu' && tmux attach -t upgrade   # background job
```
