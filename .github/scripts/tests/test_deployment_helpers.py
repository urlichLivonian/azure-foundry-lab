"""Checks for the data that deployment jobs may publish or trust."""

import sys
import json
import os
import subprocess
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from plan_summary import has_destroy, summarize  # noqa: E402
from verify_plan_run import verify_run  # noqa: E402


class PlanSummaryTests(unittest.TestCase):
    def test_counts_actions_without_exposing_resource_data(self) -> None:
        plan = {
            "resource_changes": [
                {"address": "sensitive-name", "change": {"actions": ["create"]}},
                {"address": "other-name", "change": {"actions": ["update"]}},
                {"change": {"actions": ["delete"]}},
                {"change": {"actions": ["delete", "create"]}},
                {"change": {"actions": ["read"]}},
                {"change": {"actions": ["no-op"]}},
            ]
        }
        counts = summarize(plan)
        self.assertEqual(counts, {"create": 1, "update": 1, "delete": 1, "replace": 1, "read": 1})
        self.assertNotIn("sensitive-name", str(counts))
        self.assertTrue(has_destroy(counts))

    def test_empty_plan_has_no_destroy(self) -> None:
        self.assertFalse(has_destroy(summarize({})))

    def test_cli_rejects_destroy_without_printing_plan_data(self) -> None:
        plan = {"resource_changes": [{"address": "confidential-resource", "change": {"actions": ["delete"]}}]}
        env = os.environ.copy()
        env.pop("GITHUB_STEP_SUMMARY", None)
        result = subprocess.run(
            [sys.executable, str(Path(__file__).resolve().parents[1] / "plan_summary.py"), "--reject-destroy"],
            input=json.dumps(plan),
            text=True,
            capture_output=True,
            env=env,
            check=False,
        )
        self.assertEqual(result.returncode, 1)
        self.assertNotIn("confidential-resource", result.stdout + result.stderr)


class PlanRunVerificationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.run = {
            "repository": {"full_name": "example/lab"},
            "workflow_id": 10,
            "id": 100,
            "run_attempt": 2,
            "event": "workflow_dispatch",
            "conclusion": "success",
            "head_branch": "main",
            "head_sha": "a" * 40,
        }
        self.expected = {
            "repository": "example/lab",
            "commit": "a" * 40,
            "workflow_id": 10,
            "run_id": 100,
            "attempt": 2,
        }

    def test_accepts_successful_current_main_plan_run(self) -> None:
        verify_run(self.run, **self.expected)

    def test_rejects_different_commit(self) -> None:
        self.run["head_sha"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "commit"):
            verify_run(self.run, **self.expected)

    def test_rejects_different_workflow_or_attempt(self) -> None:
        self.run["workflow_id"] = 11
        self.run["run_attempt"] = 3
        with self.assertRaisesRegex(ValueError, "workflow, attempt"):
            verify_run(self.run, **self.expected)

    def test_rejects_untrusted_trigger_and_failed_run(self) -> None:
        self.run["event"] = "pull_request"
        self.run["conclusion"] = "failure"
        with self.assertRaisesRegex(ValueError, "trigger, result"):
            verify_run(self.run, **self.expected)


if __name__ == "__main__":
    unittest.main()
