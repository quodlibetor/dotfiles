#!/usr/bin/env python3
"""Behavioral fixtures for the Codex supervisor Stop hook (stdlib only)."""

import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


HERE = Path(__file__).parent
SCRIPT = HERE / "stop-waiting-check.py"
if not SCRIPT.exists():
    SCRIPT = HERE / "executable_stop-waiting-check.py"
SPEC = importlib.util.spec_from_file_location("stop_hook", SCRIPT)
HOOK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(HOOK)
BODY = "---\nname: tw\ndescription: Supervise task work.\n---\n\n# tasks-workflow\n"
INJECTION = "<skill>\n<name>tw</name>\n<path>/skills/tasks-workflow/SKILL.md</path>\n" + BODY + "</skill>"


def row(kind, **payload):
    return {"type": kind, "payload": payload}


def message(role, text, **extra):
    return row("response_item", type="message", role=role,
               content=[{"type": "input_text", "text": text}], **extra)


ACTIVE = [message("user", INJECTION)]


class StopHookTests(unittest.TestCase):
    def test_injected_skill_blocks_both_names(self):
        for name in ("tw", "tasks-workflow"):
            with self.subTest(name=name):
                entries = [message("user", INJECTION.replace("<name>tw</name>", f"<name>{name}</name>"))]
                self.assertIsNotNone(HOOK.verdict({}, entries))

    def test_implicit_load_direct_and_exec_wrapped(self):
        for kind, output in (
            ("function_call_output", "Process exited with code 0\nFinal output:\n" + BODY),
            ("custom_tool_call_output", [{"type": "input_text", "text":
                "Output:\n" + json.dumps({"exit_code": 0, "output": BODY})}]),
        ):
            with self.subTest(kind=kind):
                self.assertIsNotNone(HOOK.verdict({}, [row("response_item", type=kind, output=output)]))

    def test_catalog_mentions_and_tool_arguments_do_not_activate(self):
        entries = [message("developer", "Available skills: tw\n" + INJECTION),
                   message("user", "How does $tw work?"),
                   message("assistant", "I could use the tw skill."),
                   row("response_item", type="function_call", arguments=BODY),
                   row("response_item", type="function_call_output", output="- tw: " + BODY.replace("\n", " "))]
        self.assertIsNone(HOOK.verdict({}, entries))

    def test_each_phase_outcome_allows_stop(self):
        for phrase in HOOK.ESCAPE_PHRASES:
            with self.subTest(phrase=phrase):
                self.assertIsNone(HOOK.verdict({"last_assistant_message": "Verified.\n" + phrase.upper() + "\n"}, ACTIVE))

    def test_phrase_in_middle_does_not_allow_stop(self):
        self.assertIsNotNone(HOOK.verdict({"last_assistant_message": "Phase is done. But another task remains."}, ACTIVE))

    def test_payload_wins_over_delayed_rollout(self):
        self.assertIsNone(HOOK.verdict({"last_assistant_message": "Phase is blocked."}, ACTIVE))
        self.assertIsNotNone(HOOK.verdict({"last_assistant_message": "Still working."},
                                         ACTIVE + [message("assistant", "Phase is done.", channel="final")]))

    def test_fallback_uses_current_final_only(self):
        final = message("assistant", "Phase is done.", channel="final")
        self.assertIsNone(HOOK.verdict({}, ACTIVE + [final]))
        for later in (row("turn_context", turn_id="next"),
                      row("event_msg", type="task_started"),
                      message("user", "Continue with the follow-up."),
                      message("assistant", "Phase is done.", channel="commentary")):
            with self.subTest(later=later):
                self.assertIsNotNone(HOOK.verdict({}, ACTIVE + [final, later]))

    def test_compaction_does_not_forget_activation(self):
        entries = ACTIVE + [row("compacted", message="Summary"), row("turn_context", turn_id="next")]
        self.assertIsNotNone(HOOK.verdict({}, entries))

    def test_second_stop_is_still_blocked(self):
        self.assertIsNotNone(HOOK.verdict({"stop_hook_active": True}, ACTIVE))

    def test_subagents_are_exempt_even_with_inherited_skill(self):
        for meta in ({"parent_thread_id": "parent"}, {"source": {"subagent": "review"}}):
            with self.subTest(meta=meta):
                self.assertIsNone(HOOK.verdict({}, [row("session_meta", **meta)] + ACTIVE))
        self.assertIsNone(HOOK.verdict({"hook_event_name": "SubagentStop"}, ACTIVE))

    def test_running_tools_do_not_silently_exempt_supervisor(self):
        entries = ACTIVE + [row("response_item", type="function_call_output",
                                 output=json.dumps({"session_id": 123, "agent_id": "worker"}))]
        self.assertIsNotNone(HOOK.verdict({}, entries))

    def test_cli_contract_and_malformed_input(self):
        with tempfile.TemporaryDirectory() as directory:
            transcript = Path(directory) / "rollout.jsonl"
            transcript.write_text("null\n[]\n" + json.dumps(ACTIVE[0]) + '\n{"partial":', encoding="utf-8")
            payload = {"hook_event_name": "Stop", "transcript_path": str(transcript),
                       "last_assistant_message": "The gate is running."}
            result = self.invoke(json.dumps(payload))
            self.assertEqual(json.loads(result.stdout)["decision"], "block")
            payload["last_assistant_message"] = "Phase is done."
            self.assertEqual(self.invoke(json.dumps(payload)).stdout, "")
            for invalid in ("bad JSON", "null", "[]", "{}", '{"transcript_path": []}',
                            json.dumps({"transcript_path": directory + "/missing"})):
                with self.subTest(invalid=invalid):
                    self.assertEqual(self.invoke(invalid).stdout, "")

    def invoke(self, payload):
        result = subprocess.run([sys.executable, str(SCRIPT)], input=payload,
                                text=True, capture_output=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        return result


if __name__ == "__main__":
    unittest.main()
