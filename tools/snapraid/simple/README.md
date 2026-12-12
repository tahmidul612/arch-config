# SnapRAID Simple Sync Script

## Overview

`snapraid-sync-simple.sh` is a simplified version of the full SnapRAID AIO script that:
- Runs `snapraid sync` only (no diff, scrub, or other operations)
- Parses the sync output for success/failure
- Extracts basic statistics (added, removed, updated, moved, copied files)
- Sends notifications via the n8n webhook

## Prerequisites

1. **Root access** - The script must be run as root (uses sudo)
2. **SnapRAID installed** - Must be available in PATH
3. **SnapRAID configuration** - Default location: `/etc/snapraid.conf`
4. **n8n notification script** - Must be in the same directory and executable

## Configuration

Edit the script to configure these variables:

```bash
SNAPRAID_CONF="/etc/snapraid.conf"  # Path to your SnapRAID config
N8N_NOTIFICATION="$CURRENT_DIR/n8n-notification.sh"  # n8n notification script
```

## Usage

### Basic Usage

```bash
sudo ./snapraid-sync-simple.sh
```

### Set up a Cron Job

To run automatically (e.g., daily at 2 AM):

```bash
sudo crontab -e
```

Add this line:
```
0 2 * * * /path/to/snapraid-sync-simple.sh
```

## Features

### What It Does

✅ Checks if SnapRAID is already running
✅ Runs `snapraid sync` with quiet mode (-q)
✅ Captures and logs all output to `/tmp/snapraid-sync-simple.out`
✅ Parses output for success markers ("Everything OK", "Nothing to do")
✅ Extracts file statistics from the output
✅ Sends success/failure notifications via n8n webhook
✅ Calculates and reports elapsed time

### What It Doesn't Do

❌ No DIFF operation (goes straight to SYNC)
❌ No SCRUB operation
❌ No Docker container management
❌ No SMART log collection
❌ No threshold checks (always syncs)
❌ No email notifications (n8n only)
❌ No retention/log rotation

## Output

The script produces:

1. **Console output** - Real-time progress
2. **Log file** - Full output saved to `/tmp/snapraid-sync-simple.out`
3. **n8n notification** - Summary sent to your n8n webhook

### Success Notification Example

```
[COMPLETED] SnapRAID SYNC Job (SnapRAID on hostname)

SnapRAID SYNC completed successfully

Time: 5m 32s
Added: 12 | Removed: 3 | Updated: 8 | Moved: 2 | Copied: 0

Check the full log at: /tmp/snapraid-sync-simple.out
```

### Failure Notification Example

```
[FAILED] SnapRAID SYNC Job (SnapRAID on hostname)

SnapRAID SYNC job failed or did not complete successfully

Exit Code: 1
Time: 2m 15s

Please check the full log at: /tmp/snapraid-sync-simple.out
```

## Exit Codes

- `0` - Sync completed successfully
- `1` - Sync failed or did not complete
- `1` - Pre-flight checks failed (not root, SnapRAID not found, etc.)

## Troubleshooting

### "SnapRAID is already running"

Another SnapRAID process is active. Wait for it to complete or check with:
```bash
ps aux | grep snapraid
```

### "SnapRAID binary not found"

SnapRAID is not installed or not in PATH. Install it:
```bash
sudo apt install snapraid  # Debian/Ubuntu
```

### "SnapRAID configuration file not found"

Update the `SNAPRAID_CONF` variable in the script to point to your config file.

### "n8n notification script not found"

Ensure `n8n-notification.sh` is in the same directory and is executable:
```bash
chmod +x n8n-notification.sh
```

## Comparison with Full Script

| Feature | Full AIO Script | Simple Script |
|---------|----------------|---------------|
| DIFF operation | ✅ | ❌ |
| SYNC operation | ✅ | ✅ |
| SCRUB operation | ✅ | ❌ |
| Threshold checks | ✅ | ❌ |
| Docker management | ✅ | ❌ |
| Multiple notifications | ✅ | n8n only |
| Log retention | ✅ | ❌ |
| SMART logging | ✅ | ❌ |
| Custom hooks | ✅ | ❌ |
| File size | ~1400 lines | ~200 lines |

## When to Use This Script

**Use the simple script when:**
- You want a minimal, focused sync-only solution
- You trust your data and don't need threshold checks
- You only need n8n notifications
- You want faster execution (no DIFF, SCRUB)
- You want easier maintenance and understanding

**Use the full AIO script when:**
- You need comprehensive error checking
- You want threshold protection
- You need Docker container management
- You want multiple notification methods
- You need log retention and SMART monitoring

## License

Same license as the parent SnapRAID AIO Script project.
