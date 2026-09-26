# Codex supervisor continuation

Codex's `Stop` hook can return `{"decision":"block","reason":"..."}` to
start another supervisor turn. The installed adapter is
`~/.codex/hooks/stop-waiting-check.py`; its source and behavioral tests live in
the dotfiles repo under `dot_codex/hooks/`.

It recognizes an injected `<skill>` message for `tw` / `tasks-workflow`, or
the full skill body returned by a tool read. A skill catalog entry or a casual
mention does not activate it. Activation survives compaction because the
adapter scans the session rollout. It excludes subagent sessions, which may
inherit the supervisor's skill load.

During phase work, keep going until the final message ends with a truthful
outcome: `Phase is done.`, `Phase is blocked.`, or `No phase in progress.`
Done includes authorized follow-ups agreed during the phase. Blocked explains
what needs the user or an external change. An explicit user pause or stop
always wins; do not resume against it. The guard deliberately repeats after a
second premature stop (`stop_hook_active` is not an exemption).

Use Codex's available wait/poll tools to supervise running work. The adapter
does not infer a future wakeup from tool launches: a shell session ID is not
a notification contract. Do not relaunch an existing process just to wait on it.
The Claude adapter's Agent / background Bash / Monitor exemptions cannot be
copied into Codex by renaming tool names.

Register this handler under `hooks.Stop` in `~/.codex/hooks.json`, preserving
other handlers:

```json
{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"python3 \"$HOME/.codex/hooks/stop-waiting-check.py\"","timeout":30}]}]}}
```

If an equivalent Stop handler is already registered, keep it rather than
installing a duplicate. Use `/hooks` to review/trust a new or changed hook
definition. Do not manufacture trust hashes. Hook configuration and the
transcript parser are separate: importing a Claude registration does not
convert its transcript handling.

Validation: `python3 ~/.codex/hooks/stop-waiting-check.test.py` checks activation,
continuation, completion, subagent exclusion, compaction, and the stdin/stdout
contract. Codex rollouts use `response_item` records; Claude's `assistant` /
`user` records are a different format. The authoritative closing text comes
from `last_assistant_message`, because rollout writes can lag the Stop event.
Missing or unreadable rollouts fail open. Transcript formats are not a stable
hook API, so re-check the fixtures when Codex changes that format.

Source: [Codex hooks](https://learn.chatgpt.com/docs/hooks), especially Stop,
common input fields, and hook trust.
