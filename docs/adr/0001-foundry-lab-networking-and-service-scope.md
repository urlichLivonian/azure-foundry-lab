# ADR-0001: Foundry Lab Networking and Service Scope

- **Status:** Proposed
- **Date:** 2026-12-06

## Context

The lab's Terraform foundation creates a Microsoft Foundry Account and Default Project, customer-managed Storage, Cosmos DB for NoSQL, Key Vault, and monitoring. The user selected public network access without firewalls, IP allowlists, or private endpoints. This is an explicit lab posture, not a recommended secure default.

The current Microsoft documentation conflicts on Cosmos DB throughput for Foundry Agent Service Standard Setup:

- [Microsoft Foundry Standard Agent Setup](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup) says the Cosmos account must have a total throughput limit of at least 3000 RU/s and also states that both Provisioned Throughput and Serverless modes are supported.
- [Limit total account throughput in Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/limit-total-account-throughput) says total account throughput limits are not available on Serverless accounts.

The discrepancy is unresolved in the documentation; neither page is treated as overriding the other. The user explicitly selected and reconfirmed Cosmos DB NoSQL Serverless without an account-level throughput cap. Serverless is consumption-based, but does not provide a hard account-level RU/s or spending cap.

The current foundation does not provision Azure AI Search, a model deployment, Agent Service capability settings, or runtime RBAC. Accordingly, the foundation cannot claim verified readiness for the complete Agent Service Standard Setup.

The [Microsoft Foundry Standard Agent Setup documentation](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup) also says capability settings on an existing project cannot be updated. Adding them later may require deleting and recreating the project, a potentially destructive change that can affect project identity/resource IDs and project data.

The configured Key Vault has 90-day soft delete and purge protection. AzureRM 5.16.0 defaults `recover_soft_deleted_key_vaults` to `true`, so creating a matching soft-deleted vault attempts recovery and prior contents may reappear. Purge protection prevents purging until the configured retention expires.

The selected Blob diagnostic categories can record personal or sensitive request details. The StorageBlobLogs schema includes fields such as requester UPN/object/tenant IDs, caller IP, URI, object key, and source/destination URIs. Log Analytics access and retention therefore require privacy-aware controls. This Terraform module does not assign workspace data roles.

## Decision

Record the user's selected posture: retain Cosmos DB NoSQL Serverless without an account-level throughput cap, and retain public endpoints without firewalls for this lab foundation. Do not change the Terraform mode or introduce a cap to resolve the documentation discrepancy.

Defer Agent Service, Search, model deployment, capability configuration, and runtime RBAC. Before enabling Standard Agent Service, the throughput requirement must be reconciled in Microsoft documentation or a separate architecture change must be explicitly approved. Until then, do not claim that this foundation is a complete or verified Agent Service Standard Setup.

This ADR remains **Proposed** and does not itself approve a production security posture or future architecture change.

## Alternatives considered

1. **Private networking:** Add private endpoints and network restrictions. This would provide additional network isolation, but was not selected for this foundation; it would be a change to the user's explicit public-network choice.
2. **Provisioned throughput and an account-level cap:** Change Cosmos mode to provisioned throughput and configure a cap to meet the Foundry page's stated throughput requirement. This was not selected. It would change the reaffirmed Serverless decision and requires separate architecture approval and cost review.
3. **Retain Serverless without a cap and defer Agent Service:** Preserve the user's confirmed Cosmos choice, make no unsupported readiness claim, and defer the dependent Agent Service components until the documentation is reconciled or a separate architecture change is approved. This is the selected course.

## Consequences

- The foundation remains limited to the five existing modules and does not include Search, model deployment, capability settings, or runtime role assignments.
- Cosmos Serverless remains the configured mode, with no account-level throughput cap.
- Agent Service Standard Setup readiness is unresolved and must not be represented as verified.
- The public endpoints are reachable from the internet; identity-based authorization does not remove this network exposure.
- Adding deferred capability settings may require project deletion and recreation, affecting project IDs and data; this is a separately reviewed lifecycle change.
- Creating a matching soft-deleted Key Vault attempts recovery by default with AzureRM 5.16.0; prior contents may reappear, and purge is blocked until the 90-day retention expires.
- Blob diagnostic data may contain sensitive or personal information. Restrict workspace data access with least privilege and use the minimum necessary retention; the Terraform module does not assign workspace data roles.
- This ADR records the user's selected lab posture, while its status remains Proposed.

## Security implications

Public network access without firewalls or private endpoints reduces network isolation and is not a secure default. Authentication and authorization remain Entra/RBAC-based where supported; local authentication and Storage shared-key access are disabled where configured, and Key Vault uses Azure RBAC. No runtime RBAC assignments are provisioned until a workload integration is designed. The project capability limitation makes future project recreation potentially destructive. AzureRM's default soft-deleted Key Vault recovery can restore prior contents, while purge protection blocks purge until the 90-day retention expires. Blob logs may contain sensitive/personal data; workspace access should be least-privilege, and this Terraform module does not grant data roles. Production use requires an explicit reassessment of the network posture and service-specific identity/RBAC requirements.

## Cost implications

Cosmos Serverless consumption and stored data, Storage capacity and transactions, Key Vault operations, and Log Analytics ingestion and retention can incur charges. Serverless has no hard account-level RU/s or spending cap; budgets and alerts are monitoring controls, not spending caps. Diagnostics also incur ingestion and retention costs. No Search capacity or model-token charges are introduced in this phase.

Use the minimum Log Analytics retention necessary for operations; the configurable example is 30 days. Key Vault's 90-day soft-delete retention and purge protection constrain deletion, recovery, and same-name reuse.

## References

- [Microsoft Foundry Standard Agent Setup](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup)
- [Limit total account throughput in Azure Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/limit-total-account-throughput)
- [AzureRM 5.16.0 features block](https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/v5.16.0/website/docs/guides/features-block.html.markdown)
- [StorageBlobLogs schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/storagebloblogs)
- [Foundry Agent Service environment setup](https://learn.microsoft.com/en-us/azure/foundry/agents/environment-setup)
- [Use your own resources in Foundry Agent Service](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/use-your-own-resources)
