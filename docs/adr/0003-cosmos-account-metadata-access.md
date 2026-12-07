# ADR-0003: Cosmos DB Account Metadata Access for Foundry Agents

- **Status:** Proposed
- **Date:** 2026-12-07

## Context

The Foundry project identity has the Azure control-plane Cosmos DB Operator role and the native Cosmos DB Built-in Data Contributor role scoped to the `enterprise_memory` database. After deploying the capability hosts, loading agents returned Cosmos DB 403/5301: the project identity could not perform `Microsoft.DocumentDB/databaseAccounts/readMetadata` on resource `/`. Cosmos DB SDKs request account metadata at the root scope; database-scoped metadata permissions do not cover that request.

## Decision

Define a custom Cosmos DB for NoSQL data-plane role containing only `Microsoft.DocumentDB/databaseAccounts/readMetadata` and assign it to the project identity at the Cosmos account scope. Keep the existing Built-in Data Contributor assignment scoped to `enterprise_memory`. Order the new assignment before capability host creation on fresh deployments.

## Alternatives considered

1. Move Built-in Data Contributor to the account scope. This would allow reading and writing data in every database, exceeding the access needed for the observed error.
2. Assign Built-in Data Reader at the account scope. This would allow reading data from every database.
3. Keep only the database-scoped role. It cannot authorize the observed root metadata request.

## Consequences

Terraform manages one additional Cosmos native role definition and assignment. The existing `time_sleep` resource does not necessarily run again when only this dependency is added, so allow RBAC propagation before retesting an already deployed project. The observed 403 should be retested after an authorized apply; no live verification has been performed for this proposal. Other runtime permissions may still be required.

## Security implications

The project identity can read account metadata, including database names, across the Cosmos account. It does not gain item access outside `enterprise_memory` from this new role. Cosmos native data-plane permissions are separate from Azure control-plane roles. Terraform State must remain confidential.

## Cost implications

Role definitions and assignments add no billable capacity. Retrying agent operations after access is restored can generate normal Cosmos DB request charges.

## References

- [Cosmos DB for NoSQL data-plane security reference](https://learn.microsoft.com/en-us/azure/cosmos-db/reference-data-plane-security)
- [Foundry Standard agent resources](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup)
- [AzureRM Cosmos DB SQL role definition](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_role_definition)
- [AzureRM Cosmos DB SQL role assignment](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_role_assignment)
