---
title: "Storage: mergerfs pool with SnapRAID parity"
meta: "4 data + 1 parity HDD · XFS · mergerfs 2.42 · SnapRAID 15.2"
description: "Four data disks merged at /data by mergerfs, protected by one SnapRAID parity disk"
sidebar:
  label: Overview
  order: 0
---

Bulk storage on Ollivanders is five hard drives: four data disks merged into one folder, `/data`, by [mergerfs](https://github.com/trapexit/mergerfs), and a fifth that holds [SnapRAID](https://www.snapraid.it) parity for them. Media, downloads, photos (Immich) and documents (Paperless) live there. The OS and `/home` are on SSDs (see [CachyOS](/cachyos/)).

- This page: the disks, the mergerfs pool and the SnapRAID config.
- [Nightly SnapRAID run](/storage/snapraid-maintenance/): the 4 AM script, disk health checks, and the runbook for a sync that stopped.
- [n8n email report](/storage/n8n-report/): the workflow that turns each run's log into an email.

Separate from the pool: a [travel drive](/storage/travel-drive/), one external SSD with an encrypted volume for the Mac, a boot menu and [work VMs](/storage/travel-drive-vms/).

Files: [`tools/snapraid/`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/README.md).

## Layout

| SnapRAID name | Mount | Size | Role |
| --- | --- | --- | --- |
| d1 | `/mnt/disk1` | 8 TB | data |
| d2 | `/mnt/disk2` | 10 TB | data |
| d3 | `/mnt/disk3` | 8 TB | data |
| d4 | `/mnt/disk4` | 10 TB | data (HGST Ultrastar He10) |
| parity | `/mnt/snap1` | 10 TB | SnapRAID parity, not part of the pool |
| | `/data` | 36 TB (33 TiB) | mergerfs pool of `/mnt/disk*` |

Every disk is XFS on the whole device, mounted by UUID with `nofail`.

:::why[snapraid, not raid]
The data is mostly large files that rarely change. SnapRAID computes parity on a schedule instead of on every write, so disks of different sizes mix, each disk stays a normal XFS filesystem that reads fine on its own, and losing more disks than parity covers loses only the files on those disks. The cost: anything written since the last sync isn't protected yet.
:::

## Mount the disks and the pool

The fstab lines are in [`tools/snapraid/fstab.mergerfs`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/fstab.mergerfs).

1. Install both tools: `sudo pacman -S mergerfs snapraid`.
2. Find each disk's UUID and serial, and note which serial is which `/mnt/diskN`. Device names (`/dev/sdb`) change between boots; serials and UUIDs don't.

    ```bash
    lsblk -o NAME,SIZE,SERIAL,UUID
    ```

3. Add the five XFS lines and the mergerfs line to `/etc/fstab`, create the mount points, and mount:

    ```bash
    sudo mkdir -p /mnt/disk{1..4} /mnt/snap1 /data
    sudo mount -a
    ```

Check: `findmnt /data` shows `fuse.mergerfs`, and `df -h /mnt/disk* /mnt/snap1 /data` lists all six with `/data` the sum of the four data disks.

### mergerfs options

```text
/mnt/disk*  /data  mergerfs  nonempty,category.create=mfs,func.getattr=newest,cache.files=auto-full,moveonenospc=true,dropcacheonclose=true,minfreespace=200G,fsname=mergerfs  0 0
```

| Option | What it does |
| --- | --- |
| `/mnt/disk*` | The branches. The glob picks up every data disk and leaves the parity disk (`/mnt/snap1`) out. |
| `category.create=mfs` | A new file or folder goes to the branch with the most free space, so the disks fill evenly. |
| `minfreespace=200G` | A branch with less than 200 GB free gets no new files. mergerfs never splits a file across disks, so this leaves room for files that grow. |
| `moveonenospc=true` | If a write still runs out of space, mergerfs moves the file to another branch and carries on. |
| `func.getattr=newest` | When the same path exists on several disks, `stat` reports the newest copy. |
| `cache.files=auto-full` | Uses the page cache and drops it when a file's size or mtime changes. |
| `dropcacheonclose=true` | Drops a file's cached pages when it's closed, so large media files don't push everything else out of RAM. |
| `nonempty` | Left over from older versions; mergerfs 2.42 ignores it. |
| `fsname=mergerfs` | The name `df` and `findmnt` show. |

:::caution[Write to /data, read anywhere]
Apps and containers should write through `/data`, never straight to `/mnt/diskN`; the pool handles placement. Reading a single disk directly is fine, and it's how SnapRAID sees the files.
:::

## SnapRAID config

The config is [`tools/snapraid/snapraid.conf`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/snapraid.conf), installed at `/etc/snapraid.conf`:

```text
parity /mnt/snap1/snapraid.parity
content /mnt/disk1/.snapraid.content   # one copy on every data disk
...
data d1 /mnt/disk1/
data d2 /mnt/disk2/
data d3 /mnt/disk3/
data d4 /mnt/disk4/
nohidden
exclude ...
```

- **Parity** must be at least as large as the largest data disk: 10 TB here. One parity disk survives the loss of any one disk.
- **Content files** are SnapRAID's index of every file and block. A copy on each data disk means losing any one disk still leaves three.
- **Excludes** keep out files that change all the time or can be rebuilt: databases (`*.sqlite`, the Immich and Paperless Postgres folders), app caches and thumbnails, partial downloads (`*.!qB`, `*.!sync`), `appdata/`, `tmp/`, a game server, and `/Backups/` (backups have their own copies). A file that changes during a sync is skipped with a warning, and one that changes after it can't be restored, so files like these only add noise.
- **`nohidden`** skips hidden files and folders.

Check: `sudo snapraid status` loads the content file and prints a table with one row per data disk.

## First sync

A first sync reads every data disk in full, so on 36 TB it takes a day or more. Run it in tmux so it survives a dropped SSH session:

```bash
tmux new -s snapsync 'sudo snapraid sync -h'
```

`-h` (pre-hash) reads new data twice, once to hash it and once to compute parity, so a bad read is caught before it lands in parity.

Check: the last line is `Everything OK`, and `sudo snapraid status` says `No sync is in progress`.

From then on the [nightly run](/storage/snapraid-maintenance/) keeps parity current.
