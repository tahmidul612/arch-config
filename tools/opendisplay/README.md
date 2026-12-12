# opendisplay

Files for showing the MacBook's screen in a window on the desktop with [OpenDisplay](https://github.com/peetzweg/opendisplay), built from the fork [tahmidul612/opendisplay](https://github.com/tahmidul612/opendisplay) (branch `local`: the newest upstream release plus a receiver mDNS patch and a Mac reconnect setting); neither upstream build is installed. The Mac runs its Debug build, "OpenDisplay Dev", for the bitrate setting. The guide is [`utilities/mac-display.md`](../../src/content/docs/utilities/mac-display.md).

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `od-receiver` | symlink into `~/.local/bin/` (ahead of `/usr/bin` in `PATH`) | `ln -s "$PWD/od-receiver" ~/.local/bin/` | Default. Runs the fork's build from `~/.local/lib/opendisplay/`; its GStreamer part stops by itself once `gst-plugins-bad-libs` is 1.28.10 or newer |
| `build-gst-codecs.sh` | `~/.local/lib/gst-codecs-1.28.10/` | `./build-gst-codecs.sh` (needs `meson`, `ninja`) | Default; temporary, as above |
| `od-receiver.service` | `~/.config/systemd/user/` | `systemctl --user daemon-reload && systemctl --user enable --now od-receiver` | Default (replaces the upstream package's unit; the package is not installed) |
| `app.opendisplay.Receiver.desktop` | `~/.local/share/applications/` | launcher entry; starts the service | Default |
| `sync-fork.sh` | symlink to `~/.local/bin/opendisplay-sync-fork` | rebases the fork's `local` branch onto a new upstream release, pushes it, rebuilds the receiver into `~/.local/lib/opendisplay/` | Default |
| `opendisplay-fork-sync.service`, `.timer` | `~/.config/systemd/user/` | `systemctl --user enable --now opendisplay-fork-sync.timer` (daily 04:30) | Default |
| `mac-rebuild.sh` | Mac `~/.local/bin/opendisplay-dev-rebuild` | rebuilds and reinstalls `/Applications/OpenDisplay Dev.app` when the fork moved; `--force` always | Default |
| `org.opendisplay.dev-rebuild.plist` | Mac `~/Library/LaunchAgents/` (fill in `<USER>`) | `launchctl bootstrap gui/$(id -u) …` (daily 05:15) | Default |
| `org.opendisplay.dev.plist` | Mac `~/Library/LaunchAgents/` | opens OpenDisplay Dev at login | Default |
| `kwin-rule.sh` | a rule in `~/.config/kwinrulesrc` | `./kwin-rule.sh` (environment variables for another panel size, scale or monitor) | Default |

## Differences from the copies that were run

- `kwin-rule.sh` repeats the rule that was first written by hand with `kwriteconfig6`; re-running it updates that rule instead of adding a second one.
- `build-gst-codecs.sh` repeats the build that was run by hand from the same tarball (sha256 checked).
