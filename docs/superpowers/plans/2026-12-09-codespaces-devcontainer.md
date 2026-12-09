# Codespaces Dev Container Implementation Plan

**Goal:** Provide a reproducible GitHub Codespaces environment for local development and safe repository validation.

**Architecture:** Use the official Python 3.13 Dev Container image with a pinned Poetry installation. Install pinned Terraform, TFLint, and Azure CLI through maintained Dev Container Features. Keep authentication and Terraform backend setup manual.

**Constraints:** Do not access Azure resources or remote State during setup or validation. Do not introduce secrets or real environment identifiers into the public repository. Preserve the existing Terraform provider lock file.

- [x] Inspect repository tooling, policies, and existing validation entry points.
- [x] Verify supported Dev Container image and Feature options against current documentation.
- [x] Add the container definition and Codespaces usage instructions.
- [x] Run available local formatting and metadata checks.
- [x] Record validation limits where Docker or registry access is unavailable.
