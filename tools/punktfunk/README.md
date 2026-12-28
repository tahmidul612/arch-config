# punktfunk

Helpers for the Punktfunk game-streaming host. The guide that explains them is [`src/content/docs/gaming/punktfunk.md`](../../src/content/docs/gaming/punktfunk.md).

Nothing here contains secrets or machine-specific names: the containers `game-vram` stops come from `~/.config/game-vram.conf`, and `pf-perf` reads the management URL and token from `~/.config/punktfunk/`.

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `game-vram` | `~/.local/bin/game-vram` | `install -Dm755 game-vram ~/.local/bin/`; list containers in `~/.config/game-vram.conf` as `GAME_VRAM_CONTAINERS=(name ...)`. Usage: `game-vram free`, `game-vram restore`, `game-vram check` | Default |
| `game-vram-check.service`, `game-vram-check.timer` | `~/.config/systemd/user/` | copy both, then `systemctl --user enable --now game-vram-check.timer`. Runs `game-vram check` every 5 minutes, which restores if a game's exit was missed | Default |
| `hooks.json` | `~/.config/punktfunk/hooks.json` | copy, then load with `PUT /api/v1/hooks` (see the guide) | Default |
| `gog-stream-launch` | `~/.local/bin/gog-stream-launch` | `install -Dm755 gog-stream-launch ~/.local/bin/`; in the game's Lutris YAML set `system.prefix_command: gog-stream-launch <gog-id> <game.exe>` (full path to the script, then any other prefix). The game's executable stays `GalaxyClient.exe` | Per game |
| `pf-perf` | `~/.local/bin/pf-perf` | `install -Dm755 pf-perf ~/.local/bin/`. Usage: `pf-perf [SECONDS]` during a stream, `pf-perf --vram` for VRAM per process | Default |
