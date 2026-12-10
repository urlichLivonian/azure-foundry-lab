# GitHub Actions Terraform Implementation Plan

**Goal:** Add credential-free CI and a controlled, reviewable Terraform plan/apply workflow for the lab.

**Architecture:** CI validates the `infra/` root without Azure access. Deployment is manual and split into plan and apply runs; Azure Blob stores confidential plans, while GitHub carries only a digest and sanitized counts. OIDC credentials and environment protection are configured outside the repository.

**Constraints:** Pin actions to full SHAs and Terraform to 1.17.3. Never upload plans or unsanitized logs to GitHub. Do not run Azure operations, mutate remote State, modify GitHub settings, or dispatch workflows in this task.

- [x] Inspect repository constraints, Terraform root, and workflow placeholders.
- [x] Verify GitHub OIDC, environments, AzureRM backend authentication, and Azure Blob CLI behavior.
- [x] Implement unprivileged Terraform CI.
- [x] Implement manual plan and apply workflow with private-plan integrity checks.
- [x] Add focused tests for plan summaries and run verification.
- [x] Document external prerequisites, review procedure, and costs.
- [x] Run all safe local workflow and script validation available in this environment.
