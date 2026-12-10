"""Verify a private plan came from a successful trusted workflow run."""

import json
import os
import sys


def verify_run(run: dict, *, repository: str, commit: str, workflow_id: int, run_id: int, attempt: int) -> None:
    checks = {
        "repository": run.get("repository", {}).get("full_name") == repository,
        "workflow": run.get("workflow_id") == workflow_id,
        "run ID": run.get("id") == run_id,
        "attempt": run.get("run_attempt") == attempt,
        "trigger": run.get("event") == "workflow_dispatch",
        "result": run.get("conclusion") == "success",
        "branch": run.get("head_branch") == "main",
        "commit": run.get("head_sha") == commit,
    }
    failed = [name for name, valid in checks.items() if not valid]
    if failed:
        raise ValueError(f"Plan run verification failed: {', '.join(failed)}")


def main() -> int:
    try:
        verify_run(
            json.load(sys.stdin),
            repository=os.environ["GITHUB_REPOSITORY"],
            commit=os.environ["GITHUB_SHA"],
            workflow_id=int(os.environ["EXPECTED_WORKFLOW_ID"]),
            run_id=int(os.environ["PLAN_RUN_ID"]),
            attempt=int(os.environ["PLAN_ATTEMPT"]),
        )
    except (KeyError, ValueError, TypeError, json.JSONDecodeError) as error:
        print(f"Unable to verify plan run: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
