# Azure Foundry Lab

## Prerequisites

- Azure CLI installed and authenticated
- Python 3.13 (via pyenv)
- Poetry
- Terraform >= 1.15

## Bootstrapping

Follow the instructions in [./infra/bootstrap/README.md](./infra/bootstrap/README.md) to set up the required tools and environment.

## Python (3.13 via pyenv, Poetry, `.venv`)

Poetry is configured (`poetry.toml`) to create the virtualenv in `.venv` inside the project.

```sh
pyenv install 3.13   # if not installed; version pinned in .python-version
pyenv global 3.13
poetry env use $(pyenv which python)
poetry install
poetry run python --version   # or: source .venv/bin/activate
```
