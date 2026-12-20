#!/usr/bin/env python3
"""Run the impeccable plugin's design hooks only in sessions that used the impeccable skill.

The plugin wires its detector into every session (SessionStart, PostToolUse on Edit|Write, Stop).
Settings set IMPECCABLE_HOOK_DISABLED=1, which turns those plugin hooks into no-ops. This gate
switches them back on for one session once the skill is used, and runs the same engine itself:

  impeccable-gate.py activate   UserPromptSubmit (`/impeccable ...`) and PreToolUse on Skill
                                (an agent loading impeccable): marks the session as active
  impeccable-gate.py run        PostToolUse on Edit|Write, and Stop: forwards the event to the
                                engine when the session is active, otherwise does nothing
  impeccable-gate.py end        SessionEnd: forgets the session

Markers live in $XDG_RUNTIME_DIR/claude-impeccable/ (cleared on reboot). A new session, including
one started by /clear, starts with the hooks off.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

PLUGIN_KEY = "impeccable@impeccable"
SKILL_NAMES = {"impeccable", "impeccable:impeccable"}
SLASH_RE = re.compile(r"\s*/(?:impeccable:)?impeccable(?:\s|$)")


def state_dir() -> Path:
    base = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    return Path(base) / "claude-impeccable"


def engine() -> Path | None:
    config = Path(os.environ.get("CLAUDE_CONFIG_DIR") or Path.home() / ".claude")
    try:
        installs = json.loads((config / "plugins/installed_plugins.json").read_text())["plugins"][PLUGIN_KEY]
    except (OSError, ValueError, KeyError, TypeError):
        return None
    for entry in reversed(installs):
        path = Path(entry.get("installPath", "")) / "skills/impeccable/scripts/impeccable"
        if path.is_file():
            return path
    return None


def call_engine(payload: str, timeout: float) -> subprocess.CompletedProcess | None:
    path = engine()
    if path is None:
        return None
    env = dict(os.environ)
    env.pop("IMPECCABLE_HOOK_DISABLED", None)
    try:
        return subprocess.run(["sh", str(path), "hook"], input=payload, capture_output=True,
                              text=True, env=env, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None


def wants_impeccable(event: dict) -> bool:
    name = event.get("hook_event_name")
    if name == "UserPromptSubmit":
        return bool(SLASH_RE.match(event.get("prompt") or ""))
    if name == "PreToolUse" and event.get("tool_name") == "Skill":
        return (event.get("tool_input") or {}).get("skill") in SKILL_NAMES
    return False


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    raw = sys.stdin.read()
    try:
        event = json.loads(raw)
    except ValueError:
        return 0
    session = re.sub(r"[^A-Za-z0-9_-]", "", str(event.get("session_id") or ""))
    if not session:
        return 0
    marker = state_dir() / session

    if mode == "activate":
        if wants_impeccable(event) and not marker.exists():
            marker.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            marker.touch()
            # What the plugin's SessionStart hook would have done: register the session with the
            # engine (and fetch the engine binary on first use). Its output is not needed here.
            call_engine(json.dumps({**event, "hook_event_name": "SessionStart", "source": "startup"}), 25)
        return 0

    if mode == "run":
        if not marker.exists():
            return 0
        proc = call_engine(raw, 30)
        if proc is None:
            return 0
        sys.stdout.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        return proc.returncode

    if mode == "end":
        marker.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
