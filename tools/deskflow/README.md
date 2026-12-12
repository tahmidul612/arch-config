# deskflow

Deskflow configs for one keyboard and mouse across the desktop (server), the MacBook (client, off the right edge of DP-2) and the Windows VM (client, off the left edge, hdmi mode only). The guides are [`utilities/mac-display.md`](../../src/content/docs/utilities/mac-display.md) and [`gaming/Windows VM/input.mdx`](../../src/content/docs/gaming/Windows%20VM/input.mdx).

`vm-display` (in `tools/win11-vm/looking-glass/`) copies the layout for the current VM display mode into place and keeps the server running in both modes.

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `Deskflow.host.conf` | `~/.config/Deskflow/Deskflow.conf` | fill in `<HOST>`, `<MAC>`, `<USER>`; the `[computer_win11]` block is added and removed by `vm-display` | Default |
| `layout-hdmi.conf`, `layout-lg.conf` | `~/.config/Deskflow/layouts/hdmi.conf`, `lg.conf` | fill in `<HOST>`, `<MAC>`; `vm-display` copies one to `~/.config/Deskflow/deskflow-server.conf` | Default |
| `Deskflow.mac.conf` | Mac `~/Library/Deskflow/Deskflow.conf` | fill in `<HOST>`, `<MAC>`, `<USER>` | Default |
| `org.deskflow.client.plist` | Mac `~/Library/LaunchAgents/` | `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.deskflow.client.plist` | Default |
| `Deskflow.guest.conf` | guest `C:\ProgramData\Deskflow\Deskflow.conf` | copy with the guest agent | Default |
| `make-certs.sh` | writes `./host/` and `./guest/` TLS files | run once, copy the results | Default |
| `add-client-cert.sh` | writes `./<name>/` TLS files, appends to the host's `trusted-clients` | `./add-client-cert.sh <MAC>`, copy `./<MAC>/*` to the Mac's `~/Library/Deskflow/tls/`, delete the local copy | Default (how the Mac was added) |

## Differences from the copies that were run

- The templates were written from the configs the setup produced; `make-certs.sh` and `add-client-cert.sh` repeat the certificate commands that were run by hand.
- Until 2026-12-12 these files lived in `tools/win11-vm/deskflow/`, with one layout file (`deskflow-server.conf`) and a server that ran only in hdmi mode.
