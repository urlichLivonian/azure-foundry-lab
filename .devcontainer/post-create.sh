#!/usr/bin/env bash
set -euo pipefail

poetry env use python3.13
python3 -m pipx install --python python3.13 pre-commit==4.7.0
"$HOME/.local/bin/pre-commit" install --install-hooks
