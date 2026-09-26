#!/usr/bin/env python3
"""Keep Codex tasks-workflow supervisors running until they declare a phase outcome.

Codex Stop input/output: https://learn.chatgpt.com/docs/hooks#stop
Rollout JSONL is not a stable API; the tests capture the observed Codex shapes.
Unknown or unreadable input fails open. Claude has its own transcript adapter.
"""

import json
import re
import sys
from pathlib import Path


ESCAPE_PHRASES = ("phase is blocked.", "phase is done.", "no phase in progress.")
SKILL_INJECTION = re.compile(
    r"\A\s*<skill>\s*<name>(?:tw|tasks-workflow)</name>\s*<path>[^<]+</path>"
)
SKILL_BODY = re.compile(
    r"(?:\A|\n)---\s*\nname:\s*[\"']?(?:tw|tasks-workflow)[\"']?\s*\n"
    r"(?:(?!\n---).)*\n---\s*\n+#+ tasks-workflow\b",
    re.DOTALL,
)
REASON = """The tasks-workflow skill is active, but this supervisor ended without a phase outcome.

Keep doing the authorized phase work: implement, verify, review, fix, seal, and
land as required. Include bugs, deferred work within the phase, and follow-ups
the user agreed to do during this phase. Filing a task is not completing it.

If a command or agent is still running, use the available wait/poll tools and
continue supervising. A shell session ID or detached process alone does not
guarantee another model turn. Do not relaunch work that is already running.

When stopping is justified, end the final message with exactly one of:
- "Phase is done." Only after checking all authorized phase work is complete.
- "Phase is blocked." Explain what needs the user or an external change first.
  Also respect an explicit user request to pause or stop; never resume against it.
- "No phase in progress." If this session is not doing phase work.

Use these statements because they are true, not merely to silence this hook.
Otherwise continue the work now. A prior Stop nudge is not an exemption.
"""


def texts(value):
    """Extract text from rollout content and JSON-wrapped exec results.

    functions.exec can emit several JSON results, one per line, inside a text
    block. Decode only output/text/content fields, never tool arguments or
    arbitrary dictionary values (which could merely quote a skill).
    """
    if isinstance(value, str):
        yield value
        for line in value.splitlines():
            if line.lstrip().startswith(("{", "[")):
                try:
                    nested = json.loads(line)
                except ValueError:
                    continue
                yield from texts(nested)
    elif isinstance(value, list):
        for item in value:
            yield from texts(item)
    elif isinstance(value, dict):
        for key in ("output", "text", "content"):
            if key in value:
                yield from texts(value[key])


def rows(path):
    with Path(path).open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            try:
                row = json.loads(line)
            except ValueError:
                continue  # A live rollout may end with a partially written row.
            if isinstance(row, dict):
                yield row


def verdict(payload, entries):
    """Return a continuation reason, or None to allow the supervisor to stop."""
    if payload.get("hook_event_name", "Stop") != "Stop":
        return None
    active = False
    closing = ""
    for entry in entries:
        item = entry.get("payload")
        if not isinstance(item, dict):
            continue
        kind = entry.get("type")
        if kind == "session_meta":
            source = item.get("source")
            if item.get("parent_thread_id") or (
                isinstance(source, dict) and "subagent" in source
            ):
                return None  # Forked agents can inherit a supervisor's skill load.
        elif kind == "turn_context" or (
            kind == "event_msg" and item.get("type") == "task_started"
        ):
            closing = ""  # Never borrow an escape phrase from a previous turn.
        elif kind == "response_item":
            if item.get("type") == "message":
                content = "\n".join(texts(item.get("content")))
                if item.get("role") == "user":
                    active |= bool(SKILL_INJECTION.match(content))
                    closing = ""
                elif item.get("role") == "assistant":
                    # Missing channel occurs in older rollout message records.
                    closing = content if item.get("channel") in (None, "final") else ""
            elif item.get("type") in ("function_call_output", "custom_tool_call_output"):
                active |= any(SKILL_BODY.search(s) for s in texts(item.get("output")))

    # The Stop payload is authoritative; the closing rollout row may lag it.
    said = payload.get("last_assistant_message")
    if isinstance(said, str):
        closing = said
    if not active or closing.rstrip().lower().endswith(ESCAPE_PHRASES):
        return None
    # Deliberately do not honor stop_hook_active: it would permit the second park.
    return REASON


def main():
    try:
        payload = json.load(sys.stdin)
        if not isinstance(payload, dict):
            return
        path = payload.get("transcript_path")
        if not isinstance(path, str) or not path:
            return
        blocked = verdict(payload, rows(path))
    except (ValueError, OSError, RecursionError):
        return
    if blocked:
        print(json.dumps({"decision": "block", "reason": blocked}))


if __name__ == "__main__":
    main()
