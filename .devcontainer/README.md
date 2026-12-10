# GitHub Codespaces development environment

Open this repository with **Code > Codespaces > Create codespace**. Codespaces reads `.devcontainer/devcontainer.json` and builds a Python 3.13 environment with Poetry, pipx, Terraform, TFLint, and Azure CLI. The post-create step creates the ignored project `.venv` without installing dependencies, installs pre-commit 4.7.0 in an independent pipx environment, and installs its Git hook. The configuration does not authenticate to Azure, initialize the remote Terraform backend, or deploy infrastructure.

The tool versions are pinned in the container configuration. Rebuild the Codespace after changing the configuration. Codespaces compute and storage are billed according to the account's plan and usage; stop the Codespace when it is not needed.

## Validate without Azure access

From the repository root:

```sh
python --version
poetry --version
pre-commit --version
terraform version
tflint --version
az version
poetry check
pre-commit run --all-files
terraform fmt -recursive -check
terraform -chdir=infra init -backend=false -lockfile=readonly
terraform -chdir=infra validate
cd infra && tflint
```

The Terraform initialization above downloads the declared modules and providers but does not contact the real backend. The committed `infra/.terraform.lock.hcl` controls provider selections. Do not use `terraform init -upgrade` as a validation shortcut.

## Azure access when needed

Sign in interactively with `az login --use-device-code`, select the intended subscription, and set `ARM_SUBSCRIPTION_ID` only in your current shell. Azure CLI stores its token cache inside the Codespace; run `az logout` when you no longer need Azure access. Do not put tokens, account identifiers, backend settings, or real `.tfvars` files in the repository or Codespaces secrets unless their exposure and purpose have been reviewed.

Follow [the backend setup guide](../infra/bootstrap/README.md) before any remote-backend initialization. Real Azure operations, including remote-state access, plans against the live environment, applies, and destroys, require separate authorization under `AGENTS.md`.

The [GitHub Actions deployment guide](../docs/architecture/github-actions-deployment.md) describes the separate, manually authorized plan and apply workflow. Opening a Codespace does not run it.
