# Microsoft Foundry Terraform Platform Foundation

- **Status:** Approved by user
- **Date:** 2026-12-06

## Goal

Extend the existing Terraform root into a modular, reproducible foundation for a Microsoft Foundry lab while preserving the repository's existing state, secretless authentication, and cost-awareness principles.

This phase creates the Foundry Account and initial Project, customer-managed Storage, Cosmos DB, Key Vault, and monitoring resources. It does **not** create Azure AI Search, deploy a model, or enable Foundry Agent Service Standard Setup. Those items are deferred, and the documentation conflict over the Cosmos DB throughput prerequisite must be reconciled or separately redesigned and approved before claiming Standard Agent Service readiness.

## Existing repository constraints

- Keep the current root at `infra/`; do not move it to `infra/environments/lab`.
- Preserve `azurerm_resource_group.ai_lab` at its existing root resource address and keep the `resource_group_name` output. This avoids an unnecessary Terraform state address migration.
- Keep the current Terraform and provider constraints and `.terraform.lock.hcl` selections.
- Do not change backend/bootstrap or GitHub Actions workflows in this phase.
- No ADR files currently exist under `docs/adr/`.

The official `avm-ptn-aiml-ai-foundry` pattern module was evaluated. Its current `0.14.0` release requires AzureRM `~> 4.38`, while this repository's root requires AzureRM `~> 5.0` and locks `5.16.0`. Adopting it would force an unrelated provider-family change, so this design uses focused local modules instead.

## Architecture and module boundaries

The existing root remains responsible for the resource group, naming, root variables, module composition, and stable outputs. Add these local modules under `infra/modules/`:

| Module | Responsibility |
| --- | --- |
| `foundry` | Create the Foundry Account with project management enabled (required for project creation through AzureRM) and its first (Default) Project, each with its own system-assigned identity. Do not configure Agent Service, model deployments, capability settings, or data-service connections in this phase. |
| `storage` | Create the customer-managed Storage Account with secure transport and Entra-based data access. |
| `cosmosdb` | Create a NoSQL Serverless account in one region with local authentication disabled. |
| `keyvault` | Create a Key Vault using Azure RBAC authorization, soft delete, and purge protection. |
| `monitoring` | Create a Log Analytics Workspace and Application Insights component, with configurable retention and selected diagnostics. |

Do not add a Search module, standalone identity module, or generic role-assignment module in this phase. Foundry Account and Project identities are owned by the Foundry module; no additional user-assigned identity or runtime role is needed before Agent Service is enabled.

Use the existing AzureRM 5.x provider for resources it supports. AzAPI is not needed in this phase. When Agent Service Standard Setup is added later, capability settings must be verified against current Foundry documentation and provider schemas; Microsoft documents that AzureRM does not manage capability-host configuration.

## Deferred Agent Service scope

Microsoft Foundry Agent Service Standard Setup requires customer-managed Storage, Cosmos DB, Foundry IQ (Azure AI Search), and an agent-compatible model. It also requires connections/capability settings and runtime role assignments. The current Microsoft documentation also conflicts on the Cosmos DB throughput prerequisite (see below). Because Search is deferred and the throughput requirement is unresolved:

- Do not deploy a model or create connections/capability settings now.
- Do not grant the Foundry Project identity access to Storage, Cosmos DB, Search, or Key Vault before a runtime integration exists.
- Do not describe this phase as a completed Standard Agent Service setup.
- Add the Search resource, model deployment, capability configuration, and least-privilege runtime RBAC only in a later, separately reviewed phase, after the documentation conflict is reconciled or a separate architecture change is explicitly approved.
- The current [Microsoft Foundry Standard Agent Setup documentation](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup) says capability settings on an existing project cannot be updated. Adding them later may require deleting and recreating the project; treat this as a potentially destructive change that can affect project identity/resource IDs and project data. Keep Agent Service deferred and review project recreation, data handling, and identity/RBAC changes separately.

## Security and networking

The user selected public endpoints without firewalls or IP allowlists and approved this choice in the design. The configuration will therefore keep public network access enabled and will not create private endpoints or network ACL restrictions in this phase.

Public endpoints are reachable over the internet. This is a material reduction in network isolation, even when data-plane authentication remains identity-based. To avoid weakening authentication controls:

- Disable local/key authentication where the resource and provider support it.
- Disable Storage shared-key access and anonymous blob access.
- Use TLS 1.2 or higher where configurable.
- Enable Azure RBAC authorization on Key Vault.
- Use only narrowly scoped role assignments when later integrations require them.
- Do not create any runtime role assignments until the corresponding workload is enabled.

The implementation must document this public-network exposure. It must not silently add firewalls or private networking that contradicts the selected design.

## Resource defaults, cost, and location

- Keep `swedencentral` as the parameterized default because it is already used by the root and is listed as a Foundry region. Verify availability for each included Azure service before deployment; this phase does not deploy anything.
- Retain Cosmos DB for NoSQL Serverless in one region, without an account-level throughput cap, as explicitly selected and reconfirmed by the user. This does not resolve the conflict in current Microsoft documentation: [Microsoft Foundry Standard Agent Setup](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup) says a Cosmos account must have a total throughput limit of at least 3000 RU/s and also says both Provisioned Throughput and Serverless modes are supported, while [Limit total account throughput in Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/limit-total-account-throughput) says total account throughput limits are not available on Serverless accounts. The discrepancy is unresolved in the documentation; neither page is treated as overriding the other. Preserve Serverless and no cap; do not claim readiness for the complete Agent Service Standard Setup. Serverless usage is consumption-based, but provides no hard account-level RU/s or spending cap. Before enabling Standard Agent Service, reconcile the requirement or obtain explicit approval for a separate architecture change.
- Use a single-region Storage Account and avoid optional redundancy or capacity increases without a cost review.
- Make Log Analytics retention configurable, with a 30-day starting value. Send only explicitly selected diagnostic categories; do not enable all logs by default or collect prompts/responses.
- Selected Blob diagnostic records may contain sensitive/personal fields, including requester UPN and object/tenant IDs, caller IP, URI, object key, and source/destination URIs. Treat Log Analytics data as potentially sensitive/personal, restrict workspace data access with least privilege, and use the minimum necessary retention. The Terraform monitoring module does not assign workspace data roles; retention remains configurable with a 30-day starting value. See the [StorageBlobLogs schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/storagebloblogs).
- No Search capacity or model-token charges are introduced in this phase. Cosmos Serverless consumption, Storage operations/capacity, Key Vault operations, and Log Analytics ingestion/retention can still incur charges.
- Key Vault uses 90-day soft delete and purge protection. With the AzureRM 5.16.0 default `recover_soft_deleted_key_vaults = true`, creating a matching soft-deleted vault attempts recovery and prior contents may reappear; purge protection prevents purging until the configured retention expires. Document this lifecycle rather than implying recreation is a clean reset. See the [AzureRM 5.16.0 features block documentation](https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/v5.16.0/website/docs/guides/features-block.html.markdown).

## Module interfaces and outputs

All root and module inputs must have explicit types and descriptions. Add validation for constrained values such as environment names and retention periods. Pass resource IDs and other values through module inputs/outputs rather than relying on broad `depends_on` declarations.

Expose only non-secret identifiers and endpoints needed by future consumers, such as resource IDs, Foundry Account/Project identifiers, and managed-identity principal IDs. Do not output keys, connection strings, App Insights connection strings, secrets, or real environment identifiers.

Preserve the existing `resource_group_name` output. Keep example configuration placeholder-only and never add real `.tfvars`, Terraform State, saved Plans, or sensitive logs to Git.

## Validation and operational boundaries

After implementation, run the applicable local checks:

```bash
terraform fmt -recursive -check
terraform -chdir=infra init -backend=false
terraform -chdir=infra validate
tflint
git diff --check
```

Run Terraform validation without initializing the configured remote backend. Do not run `terraform plan`, `apply`, `destroy`, import/state commands, Azure provisioning, or workflow deployments as part of this phase.

## Alternatives considered

1. **Official AVM Foundry pattern module:** provides Foundry, connections, RBAC, optional Agent Service, and BYO resources, but its AzureRM `~> 4.38` requirement conflicts with the repository's AzureRM 5.x root.
2. **Focused local modules (selected):** retains current provider/state compatibility, creates clear resource boundaries, and allows Agent Service to be added when Search is chosen.
3. **Monolithic root:** has fewer files but does not meet the request for modular, reusable Terraform and makes the lab harder to study or extend.

## Architectural follow-up

Create an ADR during implementation to record the explicitly selected public-network/no-firewall posture, the deferred Agent Service lifecycle, and the cost/security consequences. Keep it **Proposed** unless the user explicitly approves the ADR decision itself.

## References

- [Microsoft Foundry Standard Agent Setup](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup)
- [Foundry Agent Service environment setup](https://learn.microsoft.com/en-us/azure/foundry/agents/environment-setup)
- [Create Foundry projects and identify the Default Project](https://learn.microsoft.com/en-us/azure/foundry/how-to/create-projects)
- [Use your own resources in Foundry Agent Service](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/use-your-own-resources)
- [Create Microsoft Foundry resources with Terraform](https://learn.microsoft.com/en-us/azure/foundry/how-to/create-resource-terraform)
- [Microsoft Foundry region support](https://learn.microsoft.com/en-us/azure/foundry/reference/region-support)
- [Limit total account throughput in Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/limit-total-account-throughput)
- [AzureRM 5.16.0 features block](https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/v5.16.0/website/docs/guides/features-block.html.markdown)
- [StorageBlobLogs schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/storagebloblogs)
- [AzureRM Cognitive Account resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cognitive_account)
- [AzureRM Cognitive Account Project resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cognitive_account_project)
- [Azure Verified Foundry pattern module, version 0.14.0](https://github.com/Azure/terraform-azurerm-avm-ptn-aiml-ai-foundry/tree/v0.14.0)
