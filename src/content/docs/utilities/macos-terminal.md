---
title: "macOS Terminal"
description: "The same kitty, fish and tmux setup on the MacBook"
---

My laptop away from home is a MacBook (Portkey). It runs the same terminal setup as the Linux machines: kitty, fish as the login shell, starship, the fish plugins and tmux, all installed from this repository's `dotfiles/` with the same scripts. This page covers what is different on macOS.

## Packages

Homebrew provides everything. The Nerd Font is what starship and eza use for icons.

```bash
brew install fish starship zoxide fzf fd bat eza tmux fastfetch
brew install --cask kitty font-jetbrains-mono-nerd-font
```

Check: `fish --version` and `kitty --version` print versions.

## fish and tmux

Clone this repository and run the same installers as on Linux:

```bash
./dotfiles/install-fish.sh
./dotfiles/install-tmux.sh
```

On macOS `install-fish.sh` also installs [`00-homebrew.fish`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/fish/conf.d/00-homebrew.fish). fish reads macOS's `/etc/paths` by itself, but Homebrew is not listed there, so without this file fish finds none of the tools above. It is named `00-` so it runs before the other `conf.d` files that check for those tools.

[`cachyos-compat.fish`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/fish/conf.d/cachyos-compat.fish) gives the Mac the same aliases as the CachyOS machines, except that `update` and `cleanup` run brew, and the pacman, journald and `ps f` aliases are left out.

Per-machine extras stay in `~/.config/fish/config.fish`, outside the repo. On the Mac that is only the fastfetch greeting.

Check: open a new kitty window; the starship prompt appears and `ls` shows eza's icons.

## fish as the login shell

macOS only accepts login shells listed in `/etc/shells`. Use Homebrew's link path, not the versioned Cellar path, so brew upgrades don't break it.

```bash
echo /opt/homebrew/bin/fish | sudo tee -a /etc/shells
chsh -s /opt/homebrew/bin/fish
```

Log out and back in, then check: `echo $SHELL` prints `/opt/homebrew/bin/fish`.

:::caution[Commands sent over SSH run in fish too]
With fish as the login shell, `ssh <MAC> 'cmd'` runs `cmd` in fish. Plain commands work, but POSIX-only syntax (`for ... do`, `[[ ... ]]`) and tools that push POSIX scripts over SSH, such as VS Code Remote-SSH, can fail. Wrap such commands in `zsh -c '...'`. Anything that prints or needs a terminal must stay inside `if status is-interactive`, or it breaks `scp` and `rsync`.
:::

:::tip[If fish breaks]
A new terminal that won't open usually means fish is missing (uninstalled, or removed from `/etc/shells` by a macOS upgrade). Run `chsh -s /bin/zsh` from any working shell, or use System Settings → Users & Groups → right-click your user → Advanced Options.
:::

## kitty

The Linux `kitty.conf` works on macOS nearly as-is: its `cmd+` shortcuts are ⌘ on the Mac. Drop `linux_display_server` and `wayland_titlebar_color`, and add:

```ini
# Option keys act as Alt: needed for fish's Alt shortcuts and fzf.fish's Ctrl+Alt bindings.
# Costs typing accented and special characters with Option inside kitty.
macos_option_as_alt yes
```

Use the **Mono** variant of the Nerd Font. kitty only offers monospaced fonts as the main font, and macOS doesn't count the plain `JetBrainsMono Nerd Font` as monospaced (its icons are double width), so kitty silently falls back to Menlo. `Nerd Font Mono` keeps the ligatures and fits each icon in one cell:

```ini
font_family family="JetBrainsMono Nerd Font Mono"
```

:::caution[No trailing comments]
kitty only accepts comments on their own line. In `map cmd+c copy_to_clipboard  # Copy`, the `# Copy` becomes part of the action, which breaks the mapping and replaces the default, so <kbd>Cmd</kbd>+<kbd>C</kbd>, <kbd>Cmd</kbd>+<kbd>V</kbd> and <kbd>Cmd</kbd>+<kbd>Q</kbd> stop working. On Linux these are Super shortcuts, so the mistake can go unnoticed there.
:::

Copy the theme files (`dark-theme.auto.conf`, `no-preference-theme.auto.conf`) and `ssh.conf` along with it. kitty on macOS reads `~/.config/kitty/` like on Linux.

Check: run `kitty --debug-font-fallback` in kitty; the new window's log lists `JetBrainsMonoNFM-Regular` under "Text fonts", not Menlo.

Check: in kitty, <kbd>Alt</kbd>+<kbd>←</kbd> moves back a word in fish instead of typing a character.

## kitten ssh between machines

[`ssh.fish`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/fish/functions/ssh.fish) wraps `ssh`. For hosts listed in `kitten_ssh_hosts`, an interactive login from a kitty window goes through `kitten ssh`, which copies kitty's terminfo and shell integration to the host. Anything else, including `ssh host cmd`, pipes, and `scp`, `rsync` and `git` (they call the ssh binary directly), uses plain ssh.

List the other machines on each one:

```fish
set -U kitten_ssh_hosts <SERVER>   # on the Mac
set -U kitten_ssh_hosts <MAC>      # on the server
```

Check: `functions ssh` shows the wrapper, and after `ssh <SERVER>` from kitty, `echo $TERM` on the server prints `xterm-kitty`.

:::note[Inside tmux]
New kitty tabs open in tmux, and kitty only guarantees `kitten ssh` outside multiplexers. It works here because `tmux.conf` sets `allow-passthrough on` and the tmux server was started from kitty, so `KITTY_WINDOW_ID` is set. If a session was started over SSH instead, `KITTY_WINDOW_ID` is missing and the wrapper falls back to plain ssh.
:::

## SSH keys in the Keychain

macOS runs an ssh-agent for you; there is no systemd socket to point at. To type a key's passphrase only once, store it in the login Keychain. Add this at the end of `~/.ssh/config`:

```ssh-config
Host *
  UseKeychain yes
  AddKeysToAgent yes
```

Check: after one login, `ssh-add -l` lists the key, and it is still listed after a reboot.

## tmux accent colour

Each machine gets its own accent in the untracked `~/.config/tmux/local.conf` (see [tmux](/utilities/tmux/)), so the status bar shows which machine you are on. TPM and the plugins install the same way as on Linux: start tmux, then press <kbd>Ctrl</kbd>+<kbd>B</kbd> <kbd>I</kbd>.
