"""Checks for the data that deployment jobs may publish or trust."""

import sys
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from plan_summary import has_destroy, summarize, summarize_by_type  # noqa: E402


class PlanSummaryTests(unittest.TestCase):
    def test_groups_actions_by_type_without_publishing_values(self) -> None:
        plan = {
            "resource_changes": [
                {
                    "type": "azurerm_storage_account",
                    "address": "module.secret.azurerm_storage_account.customer-name",
                    "change": {"actions": ["update"], "before": {"account_key": "private-key"}},
                },
                {"type": "azurerm_storage_account", "change": {"actions": ["create"]}},
                {"type": "azurerm_search_service", "change": {"actions": ["delete", "create"]}},
            ]
        }
        by_type = summarize_by_type(plan)
        self.assertEqual(by_type["azurerm_storage_account"]["create"], 1)
        self.assertEqual(by_type["azurerm_storage_account"]["update"], 1)
        self.assertEqual(by_type["azurerm_search_service"]["replace"], 1)

        env = os.environ.copy()
        env.pop("GITHUB_STEP_SUMMARY", None)
        result = subprocess.run(
            [sys.executable, str(Path(__file__).resolve().parents[1] / "plan_summary.py")],
            input=json.dumps(plan),
            text=True,
            capture_output=True,
            env=env,
            check=False,
        )
        self.assertEqual(result.returncode, 0)
        self.assertIn("azurerm_storage_account", result.stdout)
        self.assertIn("azurerm_search_service", result.stdout)
        self.assertNotIn("customer-name", result.stdout + result.stderr)
        self.assertNotIn("private-key", result.stdout + result.stderr)

    def test_rejects_untrusted_type_label_in_public_summary(self) -> None:
        plan = {"resource_changes": [{
            "type": "secret-name<script>",
            "change": {"actions": ["create"]},
        }]}
        by_type = summarize_by_type(plan)
        self.assertEqual(by_type["other"]["create"], 1)
        self.assertNotIn("secret-name", str(by_type))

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

    def test_cli_exposes_only_destroy_boolean_to_downstream_job(self) -> None:
        plan = {"resource_changes": [{
            "type": "azurerm_search_service",
            "address": "confidential-resource",
            "change": {"actions": ["delete"]},
        }]}
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "output"
            summary = Path(directory) / "summary"
            env = os.environ.copy()
            env["GITHUB_OUTPUT"] = str(output)
            env["GITHUB_STEP_SUMMARY"] = str(summary)
            result = subprocess.run(
                [sys.executable, str(Path(__file__).resolve().parents[1] / "plan_summary.py")],
                input=json.dumps(plan),
                text=True,
                capture_output=True,
                env=env,
                check=False,
            )
            self.assertEqual(result.returncode, 0)
            self.assertEqual(output.read_text(), "contains_destroy=true\n")
            self.assertNotIn("confidential-resource", summary.read_text())

    def test_check_only_rejects_destroy_without_writing_summary(self) -> None:
        plan = {"resource_changes": [{"change": {"actions": ["delete"]}}]}
        with tempfile.TemporaryDirectory() as directory:
            summary = Path(directory) / "summary"
            env = os.environ.copy()
            env["GITHUB_STEP_SUMMARY"] = str(summary)
            result = subprocess.run(
                [sys.executable, str(Path(__file__).resolve().parents[1] / "plan_summary.py"),
                 "--check-only", "--reject-destroy"],
                input=json.dumps(plan),
                text=True,
                capture_output=True,
                env=env,
                check=False,
            )
            self.assertEqual(result.returncode, 1)
            self.assertFalse(summary.exists())


if __name__ == "__main__":
    unittest.main()
