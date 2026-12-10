# GitHub Actions Terraform CI/CD

This repository has two workflows. `terraform-ci.yaml` checks every pull request and push to `main` without Azure credentials. `terraform-deploy.yaml` runs only when a trusted user manually selects **plan** or **apply** on `main`. It never deploys on a push or pull request.

The workflows pin `actions/checkout` to v6.0.3 because this repository uses Git's SHA-256 object format. Earlier checkout versions cannot reliably initialize and fetch this repository or its pull request merge commits.

The deployment workflow is **not ready to run** until the GitHub Environments, Microsoft Entra federated identities, RBAC, and private Azure Blob container below are configured and reviewed. Creating these external resources and permissions is a separate, authorized operation.

## Trust and data flow

1. CI runs the required pre-commit checks, initializes Terraform with the backend disabled, validates the `infra/` root, runs TFLint, and tests the deployment safety helpers. Its `GITHUB_TOKEN` has only `contents: read`; it has no `id-token: write` and receives no environment secrets.
2. A dispatch on `main` with either operation first runs a **plan** job using the `lab-plan` Environment and its federated identity. Terraform reads and locks remote State through Microsoft Entra ID. The binary plan is uploaded to a **private plan container**, separate from the State container, at `lab/<run-id>/<attempt>/plan.tfplan`.
3. The public plan summary shows action counts by resource type, whether deletion or replacement is present, its run ID, attempt, commit, and SHA-256 digest. It does not publish resource addresses, names, attribute values, plan JSON, or detailed logs. The full plan is available only from the private container.
4. With `operation=plan`, the workflow stops after the plan job. With `operation=apply`, a successful plan job is followed by an **apply** job waiting for approval in `lab-apply`. After approval, that job verifies `main` still points to the planned commit, downloads the plan from this same run and attempt, checks its digest and destructive actions, rechecks `main` immediately before apply, and applies that exact binary plan. It never re-plans after approval.

GitHub workflow logs and summaries are publicly visible for this repository. The plan digest, action counts, and resource types are intentionally public; the plan file and Terraform command output are not. A sanitizer that only removes Terraform fields marked `sensitive` would not protect unmarked names or values. The summary therefore uses a strict allowlist of action labels and resource type names, without rendering resource addresses or attribute diffs.

Keep Azure CLI's default JSON output available to `azure/login`, which parses `az version` during sign-in. Blob upload and download commands explicitly use `--output none` and redirect their detailed output to runner-local logs, so they do not publish deployment data.

## Provider lock file

The supported developer and CI platforms are macOS on Apple Silicon (`darwin_arm64`), macOS on Intel (`darwin_amd64`), Linux on x86-64 (`linux_amd64`), and Windows on x86-64 (`windows_amd64`). The committed `infra/.terraform.lock.hcl` must include provider checksums for all four. After intentionally updating provider selections, run the following command from `infra/` and review the lock-file diff:

```sh
terraform providers lock -platform=darwin_arm64 -platform=darwin_amd64 -platform=linux_amd64 -platform=windows_amd64
```

The local pre-commit hook and public CI run the same read-only lock-file check against all four platforms. The check uses a temporary copy of Terraform configuration and downloads signed provider packages from the public Terraform Registry. It does not contact Azure or the remote backend. CI also uses `terraform init -lockfile=readonly`; missing Linux package hashes can let initialization finish with a warning but cause `terraform validate` to reject the unpacked providers.

## GitHub configuration required

Create two GitHub Environments named exactly `lab-plan` and `lab-apply`. Restrict both to the `main` deployment branch. **Configure required reviewers for `lab-apply`; the workflow file alone cannot enforce this setting.** Disable administrator bypass, and prevent self-review if a second reviewer is available. Protect `main` so changes to Terraform and workflows require review before they can receive deployment credentials. The workflow does not create or verify these repository settings.

Set the following **environment secrets in both environments**. `AZURE_CLIENT_ID` differs between `lab-plan` and `lab-apply`; the other settings normally describe the same lab subscription and backend:

| Secret | Purpose |
| --- | --- |
| `AZURE_CLIENT_ID` | Client ID of that environment's federated deployment identity. |
| `AZURE_TENANT_ID` | Microsoft Entra tenant ID. |
| `AZURE_SUBSCRIPTION_ID` | Lab subscription ID. |
| `TF_BACKEND_RESOURCE_GROUP` | Terraform backend resource group. |
| `TF_BACKEND_STORAGE_ACCOUNT` | Backend Storage Account name. |
| `TF_BACKEND_CONTAINER` | Private State container name. |
| `TF_BACKEND_KEY` | State blob key. |
| `TF_PLAN_CONTAINER` | Separate private plan container in the same Storage Account. |

Do not place real values in workflow YAML, repository examples, pull requests, job summaries, or logs. These identifiers are configuration, not authentication secrets, but environment secrets keep them out of the public repository and delay their availability until environment protection passes. Do not create client secrets, storage keys, or SAS tokens.

## Azure configuration required

Create separate Entra applications or user-assigned managed identities for planning and applying. Configure GitHub OIDC federated credentials with issuer `https://token.actions.githubusercontent.com`, audience `api://AzureADTokenExchange`, and these exact subjects (replace only the repository owner and name in Azure):

```text
repo:<owner>/<repo>:environment:lab-plan
repo:<owner>/<repo>:environment:lab-apply
```

Keep the Terraform State container and plan container private. Grant each identity `Storage Blob Data Contributor` on the **State container**, because Terraform locks and updates the State blob. Grant the plan identity `Storage Blob Data Contributor` on the **plan container** and the apply identity only `Storage Blob Data Reader` there. Grant the plan identity the Azure control-plane and any data-plane read permissions needed for a complete refresh. Grant the apply identity only the resource-management and role-assignment permissions required by this configuration. Initial creation of the resource group may require subscription-level resource-group creation permission; the role assignments in `infra/identity.tf` require role-assignment write permission at their scopes. Review these bootstrap scopes carefully rather than granting broad permanent access by default.

Set a short Blob lifecycle retention period for saved plans after deciding how long reviews may take. The workflow intentionally does not delete the plan immediately, so an approved apply can retrieve it. Blob storage and transactions incur charges; applying a plan can create ongoing Azure charges.

## Review and apply procedure

1. Run **Terraform Deploy** on `main` with `operation=plan` to inspect changes without applying, or `operation=apply` to request approval after planning. The only other input is `allow_destroy`, which defaults to `false`. An apply run whose plan contains deletion or replacement fails before approval unless this input was enabled; its summary remains available. To allow destructive actions, start a new apply run with `allow_destroy=true` and review its new plan.
2. Read the public summary for action counts by resource type. With an authorized local Entra identity that can read the private plan container, download `lab/<run-id>/<attempt>/plan.tfplan` for **this run** using `az storage blob download --auth-mode login` into a protected local directory. Verify its SHA-256 digest against the summary, then review it with `terraform show` in that directory. **The rendered plan can contain secrets and real infrastructure identifiers; do not paste it into GitHub or public support channels.** A plan-only run cannot be passed to a later apply run; start `operation=apply` to create a new plan.
3. Approve the pending `lab-apply` job only after reviewing that exact private plan, including every deletion or replacement. GitHub enforces the configured environment approval but cannot prove that the reviewer opened the private plan. If `main` advances, the apply job fails and a new run is required. Terraform may also reject the saved plan if State changed after planning.

The workflow suppresses detailed Terraform and Azure Blob command output in public logs and deletes runner-local copies at job end. Failed runs show a generic error; investigate with an authorized local reproduction or a separately designed private diagnostics process. No plan or State file is uploaded as a GitHub Actions artifact or cache. The workflow-level concurrency group serializes deployment runs, including the wait for apply approval; other deployment requests may wait while review is pending.

## References

- [Terraform dependency lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock)
- [actions/checkout v6.0.3 release notes](https://github.com/actions/checkout/releases/tag/v6.0.3)
- [GitHub deployment environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)
- [Azure OIDC for GitHub Actions](https://learn.microsoft.com/en-us/azure/developer/github/connect-from-azure-openid-connect)
- [Terraform AzureRM backend authentication](https://developer.hashicorp.com/terraform/language/backend/azurerm)
- [Azure CLI Blob login authentication](https://learn.microsoft.com/en-us/azure/storage/blobs/authorize-data-operations-cli)
