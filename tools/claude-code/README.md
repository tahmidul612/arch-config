# claude-code

Claude Code hooks shared between machines. The guide is [`development-tools/claude-code.md`](../../src/content/docs/development-tools/claude-code.md) ("Plugin privacy and on-demand hooks").

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `impeccable-gate.py` | `~/.claude/hooks/impeccable-gate.py` | add `IMPECCABLE_HOOK_DISABLED` to `env` and the five gate hooks to `hooks` in `~/.claude/settings.json` (JSON in the guide); needs the `impeccable@impeccable` plugin | Default |
