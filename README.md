# azure-foundry-lab

## Python (3.13 via pyenv, Poetry, `.venv`)

Poetry is configured (`poetry.toml`) to create the virtualenv in `.venv` inside the project.

```sh
pyenv install 3.13   # if not installed; version pinned in .python-version
pyenv local 3.13
poetry env use $(pyenv which python)
poetry install
poetry run python --version   # or: source .venv/bin/activate
```

## Terraform (>= 1.15, azurerm provider)

```sh
cd terraform
terraform init
terraform plan -var subscription_id=<id>
```
