---
title: "Nightly SnapRAID run"
meta: "snapraid-aio-script 3.4 · root cron 04:00 · SnapRAID 15.2"
description: "The 4 AM sync and scrub, disk health checks, and what to do when the sync stops"
sidebar:
  label: Nightly SnapRAID run
---

Every night at 4 AM, [snapraid-aio-script](https://github.com/auanasgheps/snapraid-aio-script) updates parity for whatever changed on the [pool](/storage/), scrubs a slice of the array, and posts its log to n8n, which [emails a report](/storage/n8n-report/). This page covers that run, the disk checks, and the recovery runbook for a sync that didn't finish.

Files: [`tools/snapraid/aio/`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/README.md).

## Setup

| Part | Value |
| --- | --- |
| Script | upstream snapraid-aio-script v3.4, cloned to `~/Documents/repos/snapraid-aio-script/` |
| Config | [`default-run.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/aio/default-run.sh) next to the script |
| Schedule | root crontab: `0 4 * * * <AIO_DIR>/snapraid-aio-script.sh --config <AIO_DIR>/default-run.sh` |
| Report | [`n8n-notification.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/aio/n8n-notification.sh) (the script's `HOOK_NOTIFICATION`) posts the log to an n8n webhook |
| Run log | `/var/log/snapraid.log`, one line per step, every run |
| Full output | `~/.logs/snapraid/SnapRAID-<date>.txt`, kept 3 days, written only when a run gets to the end |

1. Clone the script and copy the config and hook next to it:

    ```bash
    git clone https://github.com/auanasgheps/snapraid-aio-script ~/Documents/repos/snapraid-aio-script
    cd ~/Documents/repos/snapraid-aio-script
    cp <arch-config>/tools/snapraid/aio/{default-run.sh,n8n-notification.sh} .
    chmod +x n8n-notification.sh
    ```

2. Set `SNAPRAID_LOG_DIR` in `default-run.sh` to a folder that exists (`/home/<USER>/.logs/snapraid`).
3. Put the webhook login in `/etc/snapraid-n8n.env`, readable only by root:

    ```bash
    sudo install -m600 <arch-config>/tools/snapraid/aio/n8n.env.example /etc/snapraid-n8n.env
    sudoedit /etc/snapraid-n8n.env
    ```

4. Add the cron line with `sudo crontab -e`.

:::why[secrets in /etc]
The hook used to hold the webhook URL and password in the script itself. Reading them from a root-only env file keeps the script shareable, and passing the login to curl on stdin keeps it out of `ps`.
:::

Check: run it once by hand, `sudo <AIO_DIR>/snapraid-aio-script.sh --config <AIO_DIR>/default-run.sh`. The last lines of `/var/log/snapraid.log` say `[COMPLETED] DIFF + SYNC + SCRUB Jobs`, and the report email arrives a minute later.

## What a run does

1. **Preflight.** Stops if SnapRAID is already running, if a parity or content file is missing, or if `snapraid status` says the array is **not fully synced** (see [the runbook](#a-sync-that-didnt-finish)).
2. **Stop containers** that write to the pool, so files don't change under the sync (`MANAGE_SERVICES=1`, `DOCKER_MODE=2`: stop, then start again at the end).
3. **Touch.** Gives files with a zero sub-second timestamp a real one, which SnapRAID needs to spot moved files.
4. **Diff**, then the safety checks: more than 500 deleted (`DEL_THRESHOLD`) or 500 updated (`UP_THRESHOLD`) files holds the sync back, in case a disk dropped out or something mass-deleted. After 4 held-back nights in a row (`SYNC_WARN_THRESHOLD=4`) it syncs anyway.
5. **Sync** with pre-hash (`PREHASH=1`).
6. **Scrub** 5% of the array, blocks not checked for 10 days (`SCRUB_PERCENT=5`, `SCRUB_AGE=10`). Over about 20 nights that covers everything.
7. **SMART report** and **status** go into the log (`SMART_LOG=1`, `SNAP_STATUS=1`), containers start again, and the hook posts the whole log to n8n.

To sync past the thresholds by hand, the [`force-sync.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/aio/force-sync.sh) config sets `SYNC_WARN_THRESHOLD=0`: `sudo ./snapraid-aio-script.sh --config ./force-sync.sh`.

### Containers it stops

Everything that writes to the pool stops for the run (`docker stop`, then `docker start` in the same order at the end):

```bash
SERVICES="$(docker container ls -q --filter name=immich*) $(docker container ls -q --filter name=qbittorrent*) $(docker container ls -q --filter name=^audiobookshelf$) $(docker container ls -q --filter name=^db$) $(docker container ls -q --filter name=^broker$) $(docker container ls -q --filter name=^webserver$)"
```

- **Immich** (all four containers) and **qBittorrent** by name.
- **Audiobookshelf** writes cover art and `metadata.json` into `/data/Media/Audiobooks`. It was missing until December 2026 and is the likely cause of the [July 2026 failure](#a-sync-that-didnt-finish).
- **Paperless** is `db`, `broker` and `webserver` (its Compose project, `paperlessngx`, also holds containers that don't touch the pool). The old `paperless*` filter matched none of them. Database and broker come first so they are up before the web server starts.

:::caution[Anchor short names]
`--filter name=` matches part of a name: on this machine `name=db` also catches `mongodb_server`, `qdrantdb_server` and others. Use `^db$` for an exact match, and check a filter with `docker container ls --filter <filter> --format '{{.Names}}'`.
:::

## Disk health

The nightly log carries `snapraid smart`, and the email shows it per disk. To look at one disk by hand, address it by serial, since `/dev/sdX` names change between boots:

```bash
ls -l /dev/disk/by-id/ | grep <SERIAL>               # the entry without -part
sudo smartctl -H -A -l error /dev/disk/by-id/ata-<MODEL>_<SERIAL>
sudo smartctl -t short /dev/disk/by-id/ata-<MODEL>_<SERIAL>   # about 2 minutes
sudo smartctl -l selftest /dev/disk/by-id/ata-<MODEL>_<SERIAL>
```

| Attribute | Means | Act when |
| --- | --- | --- |
| 5 `Reallocated_Sector_Ct` | sectors the drive replaced with spares | it rises |
| 197 `Current_Pending_Sector` | sectors that failed to read and wait for a rewrite | above 0: don't sync, check the disk first |
| 198 `Offline_Uncorrectable` | sectors the drive couldn't fix | above 0: don't sync, check the disk first |
| 199 `UDMA_CRC_Error_Count` | corrupted transfers between disk and controller, retried by the drive | it rises: reseat or replace the SATA cable, or move ports. The disk itself is fine. |

`snapraid smart`'s "Error Count" column is the drive's ATA error log. d4 shows `1`: a single UDMA CRC error from around April 2026, checked on 2026-12-12 (SMART PASSED, short self-test passed, no reallocated, pending or uncorrectable sectors). The drive keeps that count for life, so `1` is d4's baseline; the n8n prompt treats only a higher number as a problem.

The failure estimate (FP column) comes from SnapRAID's statistics on Backblaze data. A healthy hard disk sits at about 4% a year, so five of them give about 17% that at least one fails within a year. That is the floor for this array, not a warning; a rise on one disk is what to watch.

## A sync that didn't finish

If a sync stops partway (a crash, a reboot, or files changing under it), SnapRAID marks the array not fully synced. Every later nightly run then stops in preflight with `Stopping the script because the previous SnapRAID sync did not complete correctly`, within seconds, and runs no SMART check either. Parity falls further behind each night until someone syncs by hand.

:::note[The July 2026 case]
On 2026-07-23 two audiobook files on d2 changed size while the sync read them. SnapRAID skipped them (`2 soft errors`, `WARNING! You cannot modify files while running`), and the sync stayed at 99%. That run's status block already said `NOT fully synced`, yet it reported `[COMPLETED]`. Every run from July 24 to December 12 stopped in preflight, and it was caught 142 days later. The n8n workflow now flags stopped runs ([Detect stopped run](/storage/n8n-report/#how-it-works)).
:::

### Find when and why

```bash
sudo grep -hE "Previous sync|NOT fully synced|ERROR|WARN" /var/log/snapraid.log* | grep -v dpkg | tail -40
ls -lt ~/.logs/snapraid | head -5
stat -c '%y %n' /mnt/disk*/.snapraid.content /mnt/snap1/snapraid.parity
```

- The last `Previous sync completed successfully` and the first `NOT fully synced` bracket the failure.
- The saved run output is written only when a run reaches the end, so the newest file is the last good run. Search its sync section for `soft errors` and `Unexpected size change`.
- The content files' mtime is the last time SnapRAID saved state. If it matches the last good run, nothing ran since.

### Check before syncing

Stop and fix the disk first if any of these show up: a SMART health check or short self-test fails, a disk has pending or uncorrectable sectors above 0, the kernel log has I/O errors on an array disk (`sudo journalctl -k | grep -iE "I/O error|medium error|uncorrect"`), a data disk isn't mounted, or `snapraid status` says anything other than `NOT fully synced`. A sync over a failing disk writes its bad reads into parity.

```bash
sudo snapraid smart
sudo snapraid status
sudo snapraid diff | tail -20
findmnt /mnt/disk1 /mnt/disk2 /mnt/disk3 /mnt/disk4 /mnt/snap1
```

### Catch up

[`snapraid-catchup.sh`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/snapraid-catchup.sh) does the checks above and the sync in one root shell, so sudo's password cache can't run out during a sync that takes hours:

```bash
sudo smartctl -t short /dev/disk/by-id/ata-<MODEL>_<SERIAL>   # wait 2 minutes
tmux new -s snapsync "sudo SELFTEST_DISK=/dev/disk/by-id/ata-<MODEL>_<SERIAL> bash snapraid-catchup.sh"
```

1. **Gate.** The self-test passed, and every disk in `snapraid.conf` is mounted, SMART PASSED, with 0 pending and 0 uncorrectable sectors. Anything else stops it with nothing changed.
2. **Pause** `qbittorrent` (`docker pause`, set others with `PAUSE_CONTAINERS`). It is unpaused again however the script ends.
3. **Sync** with pre-hash, then, if the sync exited cleanly, `snapraid -p new scrub` (checks every block the sync just wrote), then `snapraid status`.

Output goes to `~/.logs/snapraid/manual-{gate,sync,scrub,status}-<date>.txt`. If the 4 AM run starts meanwhile, it sees SnapRAID running and exits.

:::why[docker pause]
Pausing freezes the container without stopping it, so nothing restarts and no settings change. Torrents (and the container's VPN) wait until the sync ends.
:::

Check: the sync log ends with `Everything OK` and exit code 0, and `manual-status-<date>.txt` says `No sync is in progress`. The next 4 AM run gets past preflight and the email says "All synced".
