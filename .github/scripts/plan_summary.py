"""Report only safe action counts from a confidential Terraform plan JSON stream."""

import argparse
import json
import os
import sys
from pathlib import Path


def summarize(plan: dict) -> dict[str, int]:
    counts = {"create": 0, "update": 0, "delete": 0, "replace": 0, "read": 0}
    for resource in plan.get("resource_changes", []):
        actions = set(resource["change"]["actions"])
        if "delete" in actions and "create" in actions:
            counts["replace"] += 1
        elif "delete" in actions:
            counts["delete"] += 1
        elif "create" in actions:
            counts["create"] += 1
        elif "update" in actions:
            counts["update"] += 1
        elif "read" in actions:
            counts["read"] += 1
    return counts


def has_destroy(counts: dict[str, int]) -> bool:
    return counts["delete"] > 0 or counts["replace"] > 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--reject-destroy", action="store_true")
    args = parser.parse_args()

    counts = summarize(json.load(sys.stdin))
    lines = [
        "### Terraform action counts",
        "",
        *(f"- {action}: {count}" for action, count in counts.items()),
        "",
        f"- Contains deletion or replacement: {'yes' if has_destroy(counts) else 'no'}",
        "",
    ]
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with Path(summary_path).open("a", encoding="utf-8") as summary:
            summary.write("\n".join(lines))
    else:
        print("\n".join(lines))

    if has_destroy(counts) and args.reject_destroy:
        print("Plan contains deletion or replacement; explicit destroy approval is required.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
