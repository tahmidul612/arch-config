# snapraid

Config and scripts for the SnapRAID array, its mergerfs pool and the nightly maintenance run with its n8n email report. The guide that explains them is [`src/content/docs/storage/`](../../src/content/docs/storage/index.md).

Nothing here contains secrets or machine-specific values. Disk UUIDs and serials are placeholders (`<DISK1_UUID>`, `<D4_SERIAL>`); the n8n webhook URL and login live in `/etc/snapraid-n8n.env` (see `aio/n8n.env.example`); email addresses and n8n credential ids in `n8n/workflow.json` are placeholders to fill in after import.

The nightly runner is the upstream [snapraid-aio-script](https://github.com/auanasgheps/snapraid-aio-script) (v3.4), cloned to `~/Documents/repos/snapraid-aio-script/`. Only its config and hook live here.

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `snapraid.conf` | `/etc/snapraid.conf` | copy; adjust `data`/`parity`/`content` paths to your mounts | Default |
| `fstab.mergerfs` | lines in `/etc/fstab` | fill in each disk's UUID (`lsblk -o NAME,SIZE,SERIAL,UUID`), `sudo mkdir -p /mnt/disk{1..4} /mnt/snap1 /data`, `sudo mount -a` | Default |
| `aio/default-run.sh` | AIO script folder, next to `snapraid-aio-script.sh` | set `SNAPRAID_LOG_DIR`; root crontab `0 4 * * * <AIO_DIR>/snapraid-aio-script.sh --config <AIO_DIR>/default-run.sh` | Default (the nightly run) |
| `aio/n8n-notification.sh` | AIO script folder (it is `HOOK_NOTIFICATION`) | `chmod +x`; needs `/etc/snapraid-n8n.env` | Default |
| `aio/n8n.env.example` | `/etc/snapraid-n8n.env` | `sudo install -m600 aio/n8n.env.example /etc/snapraid-n8n.env`, fill in URL, user, password. Readable by the user the hook runs as (root from the root crontab) | Default |
| `aio/force-sync.sh` | AIO script folder | `sudo ./snapraid-aio-script.sh --config ./force-sync.sh` | By hand only (no delete/update threshold, skips Paperless) |
| `simple/snapraid-sync-simple.sh`, `simple/simple.sh` | AIO script folder | see `simple/README.md` | Alternative (sync only, n8n notification), not scheduled |
| `snapraid-catchup.sh` | run from anywhere | `sudo SELFTEST_DISK=/dev/disk/by-id/ata-<MODEL>_<SERIAL> bash snapraid-catchup.sh` | By hand (recovery when the nightly run stops with "NOT fully synced") |
| `n8n/workflow.json` | n8n: Workflows, Import from file | set the three credentials, `<FROM_EMAIL>`, `<TO_EMAIL>`, the error workflow, `<D4_SERIAL>` in the LLM prompt; publish | Default |
| `n8n/email/` | the `Code1` node of the workflow | see `n8n/email/README.md` | Default (email template source) |
