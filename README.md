# Azure Foundry Lab

## Overview

A hands-on Infrastructure as Code laboratory focused on designing, deploying, securing, and operating Microsoft Foundry using Azure best practices.

The project aims to provide a reproducible, security-conscious reference implementation of Microsoft Foundry with customer-managed infrastructure, identity-based authentication, automated deployments, and integrated observability.

The repository also serves as an experimental environment for AI-assisted infrastructure engineering using GitHub Copilot and OpenAI Codex.

## Prerequisites

- Azure CLI installed and authenticated
- Python 3.13 (via pyenv)
- Poetry
- pipx (for isolated pre-commit installation)
- Terraform >= 1.15

For a ready-to-use cloud development environment, see the [GitHub Codespaces dev container](.devcontainer/README.md). It installs the project tools without signing in to Azure or accessing Terraform State.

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

Install the required Git hooks separately from Poetry's project environment:

```sh
pipx install pre-commit==4.7.0
pre-commit install --install-hooks
pre-commit run --all-files
```

Install [pipx](https://pipx.pypa.io/stable/how-to/install-pipx.html) for your operating system first. The pre-commit configuration checks basic file hygiene, Terraform formatting, and provider-lock coverage for the supported platforms. The provider-lock check downloads signed packages from the public Terraform Registry when Terraform files change; it does not access Azure or Terraform State. The dev container installs the hook automatically, and CI runs the same checks so a skipped local hook cannot bypass them.

## Objectives

- Develop practical expertise in the Microsoft Foundry ecosystem.
- Prepare for Microsoft AI and agentic AI certifications.
- Explore production-oriented Azure architecture and security patterns.
- Implement infrastructure provisioning and configuration using Terraform.
- Experiment with AI-assisted software and infrastructure engineering.
- Explore AI agents, Foundry IQ, MCP integrations, evaluations, and observability.
- Maintain a reproducible and publicly available reference implementation.

This project is an educational laboratory, not a production-ready or officially supported Microsoft solution.

## Scope

The laboratory focuses on Microsoft Foundry as an integrated AI platform.

Standalone Azure AI Search and custom RAG implementations are considered separate learning activities and are outside the scope of this repository, except where Azure AI Search is required as part of the Foundry infrastructure.

## Architecture Principles

### 1. Secretless Authentication

Prefer Microsoft Entra ID-based authentication over credentials and shared secrets.

- Use Managed Identities for Azure service-to-service communication.
- Use Workload Identity Federation for GitHub Actions authentication.
- Use Azure CLI credentials for local development.
- Do not introduce API keys, client secrets, storage account keys, or connection strings as authentication mechanisms.
- Any unavoidable exception must be explicitly documented and approved.

### 2. Infrastructure as Code

Terraform is the primary source of truth for Azure infrastructure.

- Provision and configure infrastructure through Terraform.
- Avoid undocumented manual changes in the Azure Portal.
- Use AzureRM as the preferred Terraform provider.
- Use AzAPI where required functionality is not supported by AzureRM.
- Document unavoidable manual bootstrap and configuration steps.
- Detect and reconcile infrastructure drift.
- Prefer Azure Verified Modules where they meet the project requirements.

### 3. Least Privilege

Every identity must receive only the permissions required to perform its intended function.

- Prefer narrowly scoped Azure RBAC assignments.
- Separate deployment identities from runtime identities.
- Separate Plan and Apply identities where technically feasible.
- Distinguish Azure control-plane and data-plane permissions.
- Avoid broad subscription-level role assignments.
- Document the purpose and scope of privileged role assignments.

### 4. Customer-Managed Infrastructure

Use Microsoft Foundry Standard Setup with customer-managed Azure resources wherever supported.

![Microsoft Foundry Standard Setup overview](docs/images/foundry_standard_connections.svg)

The target architecture includes:

- Microsoft Foundry Account and Default Project.
- Azure Storage Account.
- Azure Cosmos DB Serverless.
- Azure AI Search.
- Azure Key Vault.
- Managed Identities.
- Application Insights.
- Log Analytics Workspace.

Customer-managed resources should provide explicit control over data ownership, security, networking, observability, and lifecycle management.

### 5. Reproducibility

The laboratory must be reproducible from source-controlled configuration.

- Support repeatable infrastructure deployments.
- Support controlled infrastructure destruction and recreation.
- Maintain a separate lifecycle for Terraform bootstrap resources.
- Document deployment prerequisites and dependencies.
- Avoid hardcoded environment-specific resource identifiers.
- Ensure configuration changes are represented in source control.

### 6. Cost Awareness

The laboratory should minimize operational costs without unnecessarily compromising its educational objectives.

- Prefer consumption-based pricing where supported.
- Minimize idle infrastructure costs.
- Use free or low-cost service tiers where compatible with the required functionality.
- Configure Azure budgets and cost alerts where appropriate.
- Document resources that incur recurring charges.
- Make expensive or optional capabilities configurable.
- Require explicit approval for significant cost increases.

### 7. Observability by Design

Observability must be considered during infrastructure design rather than introduced as an afterthought.

- Configure Azure Diagnostic Settings where supported and relevant.
- Use Application Insights and Log Analytics.
- Explore AI agent tracing and evaluation capabilities.
- Monitor infrastructure health, operational errors, and AI workload behavior.
- Configure appropriate telemetry retention.
- Avoid collecting unnecessary sensitive information.
- Consider the cost of telemetry ingestion and retention.

### 8. Secure by Default

Security controls should be enabled by default wherever supported.

- Disable local authentication and shared key access.
- Disable anonymous data access.
- Require encrypted transport.
- Use Azure RBAC for resource authorization.
- Protect Terraform State and deployment artifacts.
- Prefer private networking where appropriate and economically justified.
- Explicitly document temporary security exceptions.

### 9. Version Pinning

Dependencies must be managed predictably.

- Pin the Terraform CLI version.
- Define explicit Terraform provider version constraints.
- Commit Terraform dependency lock files.
- Pin external Terraform module versions or immutable references.
- Pin GitHub Actions to full commit SHAs.
- Review dependency updates before adoption.
- Avoid uncontrolled upgrades and mutable `latest` references.

### 10. Public Repository Security

This repository is intentionally public.

All source code, documentation, commit history, pull requests, workflow logs, job summaries, caches, and uploaded artifacts must be treated as potentially publicly accessible.

The following must never be committed or publicly exposed:

- Authentication credentials and tokens.
- Real environment-specific `.tfvars` files.
- Terraform State files.
- Terraform binary or JSON Plan files.
- Unsanitized deployment logs.
- Sensitive environment configuration.
- Personal, customer, or proprietary data.

Real deployment configuration, Terraform State, and Terraform Plan files must be stored in access-controlled locations.

GitHub Secrets may be used for confidential configuration values, but not as a substitute for identity-based Azure authentication.

### 11. AI-Assisted Engineering

GitHub Copilot and OpenAI Codex are used as engineering assistants throughout the project lifecycle.

AI-generated changes are subject to the same engineering and security requirements as manually written changes.

- AI-generated code must be reviewed and validated.
- Azure service capabilities and limitations must be verified against current official documentation.
- AI assistants must not invent resource properties, API versions, or Terraform arguments.
- Architectural decisions must remain under human control.
- Destructive operations and security-sensitive changes require explicit authorization.
- Significant architectural decisions should be recorded as Architecture Decision Records.

## CI/CD Architecture

GitHub Actions is used for infrastructure validation and controlled deployment.

### Continuous Integration

Public CI workflows should not require access to the Azure environment.

Typical validation includes:

- Terraform formatting.
- Terraform validation.
- Terraform linting.
- Infrastructure security scanning.
- Secret scanning.
- Documentation validation.

Untrusted pull requests must not receive Azure authentication tokens or deployment privileges.

### Continuous Deployment

Privileged deployment workflows use Microsoft Entra Workload Identity Federation.

- Restrict deployment authentication to trusted branches or GitHub Environments.
- Generate Terraform Plans in trusted execution contexts.
- Store actual Terraform Plan files in private Azure Blob Storage.
- Publish only sanitized deployment summaries to GitHub.
- Review deployment plans before applying infrastructure changes.
- Apply the exact reviewed Terraform Plan.
- Require explicit authorization for infrastructure destruction.

See the [GitHub Actions CI/CD setup and review procedure](docs/architecture/github-actions-deployment.md) before using the deployment workflow. The required Entra identities, Azure RBAC, private plan container, and protected GitHub Environments are external prerequisites.

GitHub Actions artifacts must not be used to transfer unencrypted Terraform Plans containing real environment information.

## Terraform Backend

Terraform State is stored remotely in Azure Blob Storage.

The bootstrap infrastructure must have an independent lifecycle from the Foundry laboratory.

The backend should use:

- Microsoft Entra ID authentication.
- Container-scoped Azure RBAC.
- Disabled shared key access.
- Disabled anonymous access.
- Encryption at rest.
- Blob versioning and soft delete.
- Appropriate resource deletion protection.

Separate private containers should be used for Terraform State, deployment Plans, and environment configuration where applicable.

## Repository Structure

```text
azure-foundry-lab/
├── .devcontainer/
│   ├── Dockerfile
│   ├── devcontainer.json
│   └── README.md
├── .github/
│   ├── copilot-instructions.md
│   ├── instructions/
│   └── workflows/
│       ├── terraform-ci.yaml
│       └── terraform-deploy.yaml
├── bootstrap/
├── infra/
│   ├── modules/
│   │   ├── foundry/
│   │   ├── storage/
│   │   ├── cosmosdb/
│   │   ├── search/
│   │   ├── identity/
│   │   ├── keyvault/
│   │   └── monitoring/
├── labs/
│   ├── agents/
│   ├── evaluations/
│   ├── foundry-iq/
│   ├── mcp/
│   └── observability/
├── docs/
│   ├── architecture/
│   └── adr/
├── .gitignore
├── AGENTS.md
├── LICENSE
└── README.md
```

## Documentation

Architectural diagrams, design decisions, deployment instructions, known limitations, and operational procedures are maintained under `docs/`.

Architecture Decision Records are used to document significant technical decisions, their rationale, alternatives, and consequences.

## Project Status

Experimental — active development.

The architecture and implementation may evolve as Microsoft Foundry capabilities, Azure APIs, Terraform providers, and AI-assisted engineering tools mature.

## Disclaimer

This is an independent educational project. It is not affiliated with, endorsed by, or officially supported by Microsoft, GitHub, HashiCorp, or OpenAI.

Users are responsible for reviewing infrastructure security, service compatibility, and Azure costs before deploying this project.
