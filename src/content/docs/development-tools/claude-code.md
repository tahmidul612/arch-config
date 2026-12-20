---
title: "Claude Code"
description: "How Claude Code is configured, and how to check it after updates"
---

How [Claude Code](https://code.claude.com/docs) is configured on this machine, and how to check that the configuration is still healthy after updates.

## Where the config lives

| Path | What it holds |
| --- | --- |
| `~/.claude/settings.json` | User settings: permission mode, hooks, plugins, statusline, auto mode rules |
| `~/.claude/settings.local.json` | Per-machine overrides, such as allow rules for individual MCP tools |
| `~/.claude/hooks/` | The secret-guard hook scripts described below |
| `~/.claude/agents/` | Custom subagents |
| `<repo>/.claude/` | Project skills and settings, such as this repo's `full-system-upgrade` skill |

A second profile can live in another directory and be started with `CLAUDE_CONFIG_DIR=~/.claude-<name> claude`. It is a separate copy, not an overlay, so changes to hooks or auto mode have to be made in both profiles.

## Permission mode

The default mode is `auto`: a classifier reviews each action, and only risky ones are blocked or prompted. The classifier's picture of the environment comes from `autoMode` in user settings:

```json
"autoMode": {
  "environment": ["$defaults"]
}
```

:::caution[Keep `$defaults` in every `autoMode` list]
Each `autoMode` section (`environment`, `allow`, `soft_deny`, `hard_deny`) **replaces** the built-in list unless it contains the literal `"$defaults"`. `/auto-mode-setup` drafts entries from the project and sessions it ran in. A draft saved without `"$defaults"` pins the *Trusted repo* to that one project in every other repo, and it misses later improvements to the built-in rules. Add your own entries after `"$defaults"` and write them so they stay true, rather than describing the current state ("no remotes yet").
:::

:::note
`autoMode` is only read from user (or managed) settings. Auto mode ignores it in a repo's `.claude/settings.json` and `.claude/settings.local.json`, so a cloned repo can't widen what auto mode allows.
:::

Useful commands:

```bash
claude auto-mode config     # effective rules: your entries merged with the defaults
claude auto-mode defaults   # the built-in rules for this version
claude auto-mode critique   # AI review of your custom rules
```

## Secret-guard hooks

Three `PreToolUse` hooks keep secrets out of the conversation without blocking normal work:

| Hook | Matcher | Blocks |
| --- | --- | --- |
| `ssh-read-guard.sh` | `Read\|Grep` | Anything under `~/.ssh` except `config`, `known_hosts`, `authorized_keys` and `*.pub` |
| `env-secret-guard.py` | `Read\|Grep\|Write\|Edit` | `.env` files that hold real-looking secrets, and writes of secrets into them. Placeholder-only files such as `.env.example` stay readable |
| `bash-secret-guard.py` | `Bash` | Shell commands that would print or copy those files. Commands that only *use* them are allowed (`ssh -i`, `docker --env-file`). It asks before `cp`/`mv`/`rm`/`git` on a secret-holding `.env`. Recursive searches pass when `--include`/`--exclude`/`-g` filters keep those files out or only names and counts are printed (`-l`, `-c`); heredoc bodies are treated as data, not shell |

Each hook has `"onFailure": "block"`:

```json
{
  "type": "command",
  "command": "~/.claude/hooks/bash-secret-guard.py",
  "timeout": 10,
  "onFailure": "block"
}
```

By default a `PreToolUse` hook that crashes, times out or prints invalid JSON **fails open**, so the tool call goes ahead. With `onFailure: "block"` a broken guard blocks the call instead. If every Read or Bash call starts failing with a hook error, check that the hook's interpreter still works (for example `python3` after a Python upgrade) before suspecting Claude Code.

:::note[Why not `permissions.deny`?]
Deny rules are the usual hard block for secret files, but they match paths only. `Read(**/.env*)` would also block placeholder files and `.env` files with no secrets, and `Read(~/.ssh/**)` would block `config` and `known_hosts`. The hooks look at file contents, so they can make that distinction.
:::

To test a hook outside a session, pipe it the JSON that Claude Code sends:

```bash
echo '{"tool_name":"Read","tool_input":{"file_path":"~/.ssh/id_ed25519"}}' \
  | ~/.claude/hooks/ssh-read-guard.sh          # prints a "deny" decision
echo '{"tool_name":"Bash","tool_input":{"command":"ls"}}' \
  | ~/.claude/hooks/bash-secret-guard.py; echo $?   # no output, exit 0 = allowed
```

## Plugin privacy and on-demand hooks

Two third-party design plugins are installed from their own marketplaces: Google Chrome's [Modern Web Guidance](https://github.com/GoogleChrome/modern-web-guidance) (`modern-web-guidance@googlechrome`) and [Impeccable](https://github.com/pbakaus/impeccable) (`impeccable@impeccable`). Both send usage telemetry by default, and Impeccable also runs its design detector after every edit in every session. Both are set up to send nothing and to do nothing until a session asks for them.

### Keep them updated

Claude Code only updates a third-party marketplace on its own when its entry in `extraKnownMarketplaces` says so:

```json
"extraKnownMarketplaces": {
  "googlechrome": {
    "source": { "source": "github", "repo": "GoogleChrome/modern-web-guidance" },
    "autoUpdate": true
  },
  "impeccable": {
    "source": { "source": "github", "repo": "pbakaus/impeccable" },
    "autoUpdate": true
  }
}
```

:::why[plugin, not a copied skill]
Install Impeccable as the plugin (`/plugin marketplace add pbakaus/impeccable`). A copy made with `npx skills add` takes the skill's source template, not the built skill, and leaves out the engine, the hooks and four of the five subagents. It also never updates.
:::

Modern Web Guidance's skill runs its CLI as `npx -y modern-web-guidance@latest`, so the CLI is always current without a pinned install.

### Telemetry

| Plugin | What it sends | Off switch used here |
| --- | --- | --- |
| Modern Web Guidance | Install counts, the agent's name, the search queries the agent writes and the guide IDs it fetches (not your prompts) | `{ "telemetry": false }` in `~/.mwgrc`, and `DISABLE_TELEMETRY=1` |
| Impeccable | Which catalog design direction was shown and picked (it asks once first). A daily update check runs separately | `DO_NOT_TRACK=1`. `IMPECCABLE_OFFLINE=1` also stops the catalog fetch and update check |

The fish variables come from [`telemetry.fish`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/fish/conf.d/telemetry.fish), installed by `install-fish.sh`. `DISABLE_TELEMETRY` is also set in the `env` block of `~/.claude/settings.json`, so it applies when Claude Code doesn't start from fish. Either check is enough on its own: Modern Web Guidance turns telemetry off when `~/.mwgrc` can't be read.

Check: in a new shell, `echo $DO_NOT_TRACK $DISABLE_TELEMETRY` prints `1 1`, and `cat ~/.mwgrc` shows `"telemetry": false`.

Modern Web Guidance has no hooks. It only runs when its skill is used, so it needs no gate.

### Impeccable hooks only when asked

The plugin registers `SessionStart`, `PostToolUse` (`Edit|Write`) and `Stop` hooks. In every session they add Impeccable's build notes at start, scan each edited UI file and run a deep pass before the agent finishes. Here they run only in a session that has used the skill: after you type `/impeccable ...`, or after an agent loads the skill through the Skill tool.

:::why[a gate instead of editing hooks.json]
The plugin's `hooks.json` is replaced on every update, and Claude Code can't turn off one plugin's hooks. The engine's own `IMPECCABLE_HOOK_DISABLED` variable is the switch it is built to obey.
:::

Two parts:

1. `IMPECCABLE_HOOK_DISABLED=1` in the settings `env` turns the plugin's own hooks into no-ops everywhere. The engine checks it before anything else.
2. [`impeccable-gate.py`](https://github.com/tahmidul612/arch-config/blob/main/tools/claude-code/impeccable-gate.py) in `~/.claude/hooks/` marks a session as active when the skill is used. For an active session it runs the same engine with the variable removed. The mark lives in `$XDG_RUNTIME_DIR/claude-impeccable/`, keyed by session ID, so `/clear`, a new session or a reboot starts with the hooks off again.

Add to `~/.claude/settings.json`, keeping the existing hooks:

```json
"env": {
  "IMPECCABLE_HOOK_DISABLED": "1"
},
"hooks": {
  "UserPromptSubmit": [
    { "hooks": [{ "type": "command", "command": "~/.claude/hooks/impeccable-gate.py activate", "timeout": 30 }] }
  ],
  "PreToolUse": [
    { "matcher": "Skill", "hooks": [{ "type": "command", "command": "~/.claude/hooks/impeccable-gate.py activate", "timeout": 30 }] }
  ],
  "PostToolUse": [
    { "matcher": "Edit|Write", "hooks": [{ "type": "command", "command": "~/.claude/hooks/impeccable-gate.py run", "timeout": 35 }] }
  ],
  "Stop": [
    { "hooks": [{ "type": "command", "command": "~/.claude/hooks/impeccable-gate.py run", "timeout": 35 }] }
  ],
  "SessionEnd": [
    { "hooks": [{ "type": "command", "command": "~/.claude/hooks/impeccable-gate.py end", "timeout": 10 }] }
  ]
}
```

The gate finds the engine through `plugins/installed_plugins.json`, so it follows plugin updates. With the variable set, the skill's context step reports `MANUAL_DETECTOR_REQUIRED`, and the agent runs one detector scan at the end of an Impeccable task. That's expected.

Check: in a project with an HTML file, edit it in a new session; no `[impeccable@1]` findings appear. Type `/impeccable audit <file>`, edit again, and the findings appear after the edit. Outside a session:

```bash
echo '{"session_id":"t","hook_event_name":"UserPromptSubmit","prompt":"/impeccable"}' \
  | ~/.claude/hooks/impeccable-gate.py activate
ls $XDG_RUNTIME_DIR/claude-impeccable/          # t
echo '{"session_id":"t","hook_event_name":"SessionEnd"}' | ~/.claude/hooks/impeccable-gate.py end
```

## Custom subagents

A subagent's `tools:` frontmatter is an allowlist, and MCP tools must be listed by their full name. The Context7 docs agent, for example, needs the names of the claude.ai connector tools:

```yaml
tools: mcp__claude_ai_Context7__resolve-library-id, mcp__claude_ai_Context7__query-docs, Read, Grep, Glob
```

When a connector or plugin renames its tools, agents that list the old names lose access without any error.

## Health checks

Run these after a Claude Code update, or when something seems off:

```bash
claude doctor                          # install method, version, auto-updates, search
claude mcp list                        # connection status of every MCP server
claude plugin list                     # enabled/disabled plugins and load errors
claude plugin validate ~/.claude       # skills, agents and commands
claude plugin validate ~/.agents/skills  # skills symlinked into ~/.claude/skills (validate doesn't follow symlinks)
claude auto-mode config                # the auto mode rules actually in effect
```

Inside a session, `/doctor` runs a fuller check that can also fix problems, and `/hooks` lists the hooks that are loaded.
