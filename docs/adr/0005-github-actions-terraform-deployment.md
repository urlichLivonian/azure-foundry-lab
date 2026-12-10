# ADR-0005: GitHub Actions Terraform Validation and Deployment

- **Status:** Proposed
- **Date:** 2026-12-09

## Context

The repository is public and contains a Terraform root under `infra/`. Terraform State, saved plans, plan JSON, and detailed deployment logs can contain confidential Azure data. CI must accept untrusted pull requests without exposing Azure access; deployment must use secretless authentication and apply an explicitly reviewed plan.

## Decision

Run formatting, provider-lock coverage checks for supported platforms, backend-disabled initialization, validation, and linting on pull requests and pushes to `main` with read-only GitHub permissions and no Azure credentials. Use a separate manually dispatched deployment workflow, restricted to `main`, with distinct `lab-plan` and `lab-apply` GitHub Environments and federated Azure identities. Both `plan` and `apply` operations first create a saved plan in `lab-plan`. A `plan` run stops there; an `apply` run waits for required `lab-apply` approval and then applies the exact saved plan from the same run. Store saved plans only in a private Azure Blob container, separate from the State container. Publish only action counts by resource type, a destructive-action flag, commit, run identifiers, and the SHA-256 digest. Pass the digest internally between jobs. Reject deletion or replacement in an apply run unless `allow_destroy` was explicitly enabled. No deployment occurs on push or pull request.

## Alternatives considered

1. Upload plans as GitHub Actions artifacts: rejected because public workflow artifacts and logs are not an appropriate store for confidential plans.
2. Re-plan during apply: rejected because the applied plan would differ from the reviewed plan.
3. Separate plan and apply workflow runs with manually supplied plan identifiers and digest: rejected because the handoff is error-prone while a job dependency can bind the same-run plan to the apply job.
4. Publishing a redacted attribute diff in GitHub: rejected because Terraform's sensitivity markings do not cover every confidential name or value.

## Consequences

An apply requires one manual workflow run and a private plan container. Plan and apply identities need different federated credentials tied to their GitHub Environments and their own least-privilege Azure RBAC. The apply environment must require reviewers and restrict deployment to `main`; these settings and Azure identities are external prerequisites and are not created by these workflow files. A reviewer must retrieve and inspect the exact private plan before approval. The workflow cannot prove the plan was opened. The deployment workflow cannot work until the external prerequisites are configured and tested. Workflow-level concurrency holds other deployment runs while an apply waits for approval.

## Security implications

Untrusted pull requests never receive OIDC permission or Azure credentials. Environment-scoped identifiers and backend settings stay out of the repository. Saved plans and detailed Terraform output never enter GitHub logs, summaries, caches, or artifacts. Resource type names and action counts are intentionally public; addresses and attribute values stay private. The plan digest is not confidential and protects against applying different blob content. The plan identity can write the private plan container; the apply identity needs only read access there. The backend retains Microsoft Entra authentication. Human reviewers must inspect the private plan before approving apply; a digest alone does not explain its effects. Approval protection must be configured on `lab-apply` outside the workflow.

## Cost implications

CI and deployment jobs use GitHub Actions runner time. The private plan container incurs Blob storage and transaction charges; apply may create or change billable Azure resources. Keep plan retention short using a storage lifecycle rule configured outside this workflow. No Azure resource or GitHub setting is changed by this ADR.

## References

- [GitHub deployment environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)
- [GitHub OIDC with Azure](https://learn.microsoft.com/en-us/azure/developer/github/connect-from-azure-openid-connect)
- [Terraform AzureRM backend OIDC](https://developer.hashicorp.com/terraform/language/backend/azurerm)
- [Terraform AzureRM provider OIDC](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/guides/service_principal_oidc)
