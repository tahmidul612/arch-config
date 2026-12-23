---
title: "Docker log and resource limits"
meta: "Docker Engine 29 · Compose 5 · systemd-journald"
description: "Caps on container logs, memory, CPU and processes, so one container can't take the machine down"
---

By default Docker's `json-file` log has no size limit, and a container can use all the memory and CPU of the host. This page caps the logs once for the whole host, then sets memory, CPU and process limits per service.

Files: [`tools/docker-limits/`](https://github.com/tahmidul612/arch-config/blob/main/tools/docker-limits/README.md).

## Cap the logs

| Log | Cap | Set in |
| --- | --- | --- |
| Each container's output | 3 files of 20 MB, so about 60 MB | `/etc/docker/daemon.json` |
| systemd journal | 500 MB | `/etc/systemd/journald.conf.d/10-journal-size.conf` |

:::why[local, not json-file]
Docker's `local` driver stores logs in a more compact format and compresses rotated files. `docker logs` works the same. Stay on `json-file` if another program reads the log files directly.
:::

1. Preview the change. The script merges into an existing `daemon.json`, keeps limits that are already set, and leaves every other key alone.

    ```bash
    ./tools/docker-limits/apply.sh --dry-run
    ```

2. Install it. The old file is backed up next to the new one, and `dockerd --validate` checks the result first.

    ```bash
    sudo ./tools/docker-limits/apply.sh
    ```

3. Restart both services. This stops every running container for a moment, unless `live-restore` is on.

    ```bash
    sudo systemctl restart systemd-journald docker
    ```

4. Recreate the containers, one stack at a time. Docker copies the log settings into a container when it is created, so a restart alone changes nothing for existing ones.

    ```bash
    docker compose up -d --force-recreate
    ```

:::caution[Recreating a container deletes its log]
Save anything you still need first: `docker logs <CONTAINER> > old.log 2>&1`.
:::

Check: every container shows `max-size` in its log options. An empty `map[]` means it was created before the change and has no cap (or relies on the driver's default).

```bash
docker ps -aq | xargs docker inspect --format '{{.Name}} {{.HostConfig.LogConfig.Type}} {{.HostConfig.LogConfig.Config}}'
journalctl --disk-usage
```

## Limit memory, CPU and processes

`daemon.json` has no default for these, so they go on each service in its compose file. `docker compose up` applies `deploy.resources.limits` without Swarm.

```yaml
services:
  app:
    deploy:
      resources:
        limits:
          memory: 512M
          cpus: '1.0'
          pids: 256
```

What happens at each limit:

- **memory**: the kernel kills a process in the container, usually the main one (exit code 137). Set it above the real peak.
- **cpus**: the container is slowed down, never killed. `'1.0'` is one core's worth of time.
- **pids**: new processes and threads fail to start. Threads count, so Java and Node services need more than their process count suggests.

To pick a memory value, run the service through its heaviest job and read the peak. Add about 50% for small services.

```bash
docker stats --no-stream
cat /sys/fs/cgroup/system.slice/docker-$(docker inspect -f '{{.Id}}' <CONTAINER>).scope/memory.peak   # bytes
```

:::why[Heap is not the whole JVM]
`-Xmx` limits only the Java heap. Threads, compiled code and native buffers come on top, so a container limit equal to the heap gets the server killed.
:::

For Java, start from the heap size plus 25%, with at least 512 MB on top. A server with an 8 GB heap gets a 10 GB limit.

Check: `docker stats` shows your limit in the `MEM USAGE / LIMIT` column instead of the host's total memory, and this prints `false` after a busy day:

```bash
docker inspect --format '{{.State.OOMKilled}}' <CONTAINER>
```

## Docker inside WSL2

The same script works in a WSL2 distribution that runs Docker Engine with systemd. Two things differ.

**Memory and CPU** also have a ceiling for the whole VM, in `%UserProfile%\.wslconfig`. Keep the limits of the containers that run together below `memory`, with 1 GB or more to spare for Docker and the system.

```ini
[wsl2]
memory=14GB
processors=8
```

**Disk**: the distribution lives in one file, `ext4.vhdx`. It grows as Linux writes and doesn't shrink by itself when you delete files. Linux sees a disk of up to 1 TB whatever the Windows drive has left, so `df` inside WSL can look fine while the drive is full.

- Watch the free space of the Windows drive, not only `df` in Linux.
- Caps limit future growth. They don't give back space the file has already taken.
- To shrink the file, first free space inside Linux, for example with `docker image prune`. Then back up, run `wsl --shutdown`, and compact the file with `diskpart` (`select vdisk file="<PATH>\ext4.vhdx"`, then `compact vdisk`).

:::danger[Back up before touching ext4.vhdx]
It holds the whole distribution, volumes included. Never compact, move or resize it while WSL is running.
:::

Check, in PowerShell:

```powershell
Get-PSDrive -PSProvider FileSystem
Get-Item "<PATH>\ext4.vhdx" | Select-Object Length
```
