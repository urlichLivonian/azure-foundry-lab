"""Report only safe action counts from a confidential Terraform plan JSON stream."""

import argparse
import json
import os
import re
import sys
from pathlib import Path


ACTION_NAMES = ("create", "update", "delete", "replace", "read")
SAFE_TYPE = re.compile(r"[a-z][a-z0-9_]{0,127}\Z")


def empty_counts() -> dict[str, int]:
    return {action: 0 for action in ACTION_NAMES}


def action_for(resource: dict) -> str | None:
    actions = set(resource["change"]["actions"])
    if "delete" in actions and "create" in actions:
        return "replace"
    for action in ("delete", "create", "update", "read"):
        if action in actions:
            return action
    return None


def summarize(plan: dict) -> dict[str, int]:
    counts = empty_counts()
    for resource in plan.get("resource_changes", []):
        action = action_for(resource)
        if action:
            counts[action] += 1
    return counts


def summarize_by_type(plan: dict) -> dict[str, dict[str, int]]:
    by_type: dict[str, dict[str, int]] = {}
    for resource in plan.get("resource_changes", []):
        action = action_for(resource)
        if not action:
            continue
        raw_type = resource.get("type")
        resource_type = raw_type if isinstance(raw_type, str) and SAFE_TYPE.fullmatch(raw_type) else "other"
        by_type.setdefault(resource_type, empty_counts())[action] += 1
    return by_type


def has_destroy(counts: dict[str, int]) -> bool:
    return counts["delete"] > 0 or counts["replace"] > 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--reject-destroy", action="store_true")
    parser.add_argument("--check-only", action="store_true")
    args = parser.parse_args()

    plan = json.load(sys.stdin)
    counts = summarize(plan)
    by_type = summarize_by_type(plan)
    lines = [
        "### Terraform action counts",
        "",
        *(f"- {action}: {count}" for action, count in counts.items()),
        "",
        f"- Contains deletion or replacement: {'yes' if has_destroy(counts) else 'no'}",
        "",
        "### Actions by resource type",
        "",
        "| Resource type | Create | Update | Delete | Replace | Read |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
        *(
            "| " + resource_type + " | " + " | ".join(str(row[action]) for action in ACTION_NAMES) + " |"
            for resource_type, row in sorted(by_type.items())
        ),
        "",
    ]
    if not args.check_only:
        summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
        if summary_path:
            with Path(summary_path).open("a", encoding="utf-8") as summary:
                summary.write("\n".join(lines))
        else:
            print("\n".join(lines))
        output_path = os.environ.get("GITHUB_OUTPUT")
        if output_path:
            with Path(output_path).open("a", encoding="utf-8") as output:
                output.write(f"contains_destroy={'true' if has_destroy(counts) else 'false'}\n")

    if has_destroy(counts) and args.reject_destroy:
        print("Plan contains deletion or replacement; explicit destroy approval is required.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
