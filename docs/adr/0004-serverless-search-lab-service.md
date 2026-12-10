# ADR-0004: Separate Serverless Azure AI Search Service

- **Status:** Proposed
- **Date:** 2026-12-09

## Context

The lab already has a Free-tier Azure AI Search service connected to the Foundry project for agent indexing. A separate Serverless service allows the lab to evaluate consumption-based Search without replacing that service or changing the project's existing connection and RBAC assignments. The current AzureRM Search resource does not support the `serverless` SKU, while the Search management API does.

## Decision

Add a second Search service in the lab resource group using AzAPI and the stable `2026-11-01` API. Give it a distinct name, disable local key authentication, and retain the lab's existing public-network posture. Keep it unconnected to the Foundry project until a specific integration and its RBAC requirements are reviewed. Do not configure replicas or partitions for Serverless.

## Alternatives considered

1. Replace the Free service: this would change an existing Foundry connection and could require resource replacement.
2. Use `azurerm_search_service`: the current provider schema does not list `serverless` as a supported SKU.
3. Use AzAPI for an independent service: this preserves existing Terraform addresses and permits the supported Serverless SKU.

## Consequences

The service is managed in the same Terraform lifecycle as the lab. The default `swedencentral` region currently supports Serverless, but availability for other configured regions and subscription capacity must be checked before deployment. Serverless cannot be migrated to or from another pricing tier. No Foundry project connection or RBAC grant is added for this service.

## Security implications

API key authentication is disabled. The public endpoint remains reachable under the lab's documented network posture; callers still require Microsoft Entra authorization and appropriate Search roles. No identity or role is granted implicitly.

## Cost implications

Serverless bills for compute usage and indexed storage. It has no fixed Search Unit capacity to reserve, but stored indexes can incur charges while idle. Costs depend on query and indexing volume, index size, and region; no numeric estimate is possible without a workload assumption. Review pricing and a Terraform plan before any authorized deployment.

## References

- [Search pricing models and tiers](https://learn.microsoft.com/en-us/azure/search/search-sku-tier)
- [Supported Search regions](https://learn.microsoft.com/en-us/azure/search/search-region-support)
- [Search service API 2026-11-01](https://learn.microsoft.com/en-us/azure/templates/microsoft.search/2026-11-01/searchservices)
- [AzureRM Search service resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/search_service)
