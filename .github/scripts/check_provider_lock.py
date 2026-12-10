#!/usr/bin/env python3
"""Verify the committed Terraform provider lock for supported platforms."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


PLATFORMS = ("darwin_arm64", "darwin_amd64", "linux_amd64", "windows_amd64")
ROOT = Path(__file__).resolve().parents[2]
INFRA = ROOT / "infra"
LOCK_FILE = ".terraform.lock.hcl"


def copy_terraform_configuration(destination: Path) -> None:
    for directory, subdirectories, filenames in os.walk(INFRA):
        subdirectories[:] = [
            name for name in subdirectories if not name.startswith(".")
        ]
        for filename in filenames:
            if not (filename.endswith(".tf") or filename.endswith(".tf.json")):
                continue
            source = Path(directory) / filename
            target = destination / source.relative_to(INFRA)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)


def main() -> int:
    committed_lock = INFRA / LOCK_FILE
    if not committed_lock.is_file():
        print(f"Missing {committed_lock.relative_to(ROOT)}", file=sys.stderr)
        return 1

    with tempfile.TemporaryDirectory(prefix="terraform-provider-lock-") as temporary:
        workdir = Path(temporary)
        copy_terraform_configuration(workdir)
        shutil.copy2(committed_lock, workdir / LOCK_FILE)
        modules = subprocess.run(
            ["terraform", "get", "-no-color"],
            cwd=workdir,
            capture_output=True,
            text=True,
        )
        if modules.returncode:
            print(modules.stdout, end="", file=sys.stderr)
            print(modules.stderr, end="", file=sys.stderr)
            return modules.returncode
        command = ["terraform", "providers", "lock"] + [
            f"-platform={platform}" for platform in PLATFORMS
        ]
        result = subprocess.run(command, cwd=workdir, capture_output=True, text=True)
        if result.returncode:
            print(result.stdout, end="", file=sys.stderr)
            print(result.stderr, end="", file=sys.stderr)
            return result.returncode
        if (workdir / LOCK_FILE).read_bytes() != committed_lock.read_bytes():
            print(
                "infra/.terraform.lock.hcl is incomplete for the supported platforms.\n"
                "Run 'terraform providers lock "
                + " ".join(f"-platform={platform}" for platform in PLATFORMS)
                + "' from infra/ and stage the updated lock file.",
                file=sys.stderr,
            )
            return 1

    print("Provider lock covers all supported platforms.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
