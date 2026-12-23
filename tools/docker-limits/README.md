# docker-limits

Caps container logs and the systemd journal on a Docker Engine host, so neither can fill the disk. The guide page is [Docker log and resource limits](https://archconfig.tahmidul612.com/utilities/docker-limits/), which also covers memory, CPU and pids limits (those are set per service, in each compose file).

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `apply.sh` | the two files below | `./apply.sh --dry-run`, then `sudo ./apply.sh` | Default |
| `daemon.json` | merged into `/etc/docker/daemon.json` | done by `apply.sh` | Default |
| `10-journal-size.conf` | `/etc/systemd/journald.conf.d/` | done by `apply.sh` | Default |

Needs `jq` and `dockerd` (Docker Engine, not Docker Desktop).

## What apply.sh does

- Adds only the limits that are missing. A `max-size`, `max-file` or `SystemMaxUse` that is already set stays, and so does every other `daemon.json` key (the NVIDIA runtime, for example).
- Keeps an existing `json-file` driver and adds the size options to it. Any other driver, such as `journald`, is left alone.
- Checks the merged file with `dockerd --validate` before installing it, and copies the old one to `daemon.json.bak-<date>-<time>`.
- Restarts nothing. Docker needs a restart, and each container needs to be recreated, before the log caps apply.

## Undo

```sh
sudo cp -a /etc/docker/daemon.json.bak-<date>-<time> /etc/docker/daemon.json   # no backup means there was no file before: delete it
sudo rm /etc/systemd/journald.conf.d/10-journal-size.conf                      # only if apply.sh installed it
sudo systemctl restart systemd-journald docker
```
