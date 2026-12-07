# ADR-0002: Foundry Project Application Insights Connection

- **Status:** Proposed
- **Date:** 2026-12-07

## Context

The Foundry project and workspace-based Application Insights component are managed in the `infra/` root. ADR-0001 proposed deferring connections in the initial foundation; this proposal records the requested observability connection as a change to that scope. AzureRM 5.16.0 does not offer `AppInsights` as a category for its Entra ID project connection resource. Microsoft documents a project connection with `category = AppInsights`, `authType = ProjectManagedIdentity`, and the full Application Insights connection string in connection metadata. The connection string is routing metadata for this integration; it is not used as an API key for authentication.

## Decision

Propose managing this one project connection with AzAPI and the stable `2025-06-01` Cognitive Services API. Use the project's system-assigned identity for trace ingestion, grant it Monitoring Metrics Publisher on the Application Insights component, and disable local authentication on that component. Pass the required connection string through AzAPI's write-only `sensitive_body`, rather than its ordinary `body`. Grant the project identity Reader on Application Insights for trace-based evaluations. Add Privileged Monitoring Data Reader only if the trace tables are protected. Human trace viewers need their own Log Analytics Reader assignment.

## Alternatives considered

1. AzureRM project connection with Entra ID: its allowed categories exclude `AppInsights`.
2. AzAPI connection with `ApiKey` authentication: conflicts with the lab's secretless authentication requirement.
3. Portal-created connection: would leave connection configuration outside Terraform.

## Consequences

The root module gains an AzAPI provider dependency. The connection depends on the project identity, Application Insights, and the publisher role assignment. The provider must be installed and the configuration validated locally before deployment. Azure behavior and trace ingestion remain unverified until an authorized deployment and trace test. If the project already has an Application Insights connection, reconcile that existing connection before creating another; Foundry permits only one per project.

## Security implications

The required connection string is sensitive metadata even with identity-based ingestion. AzAPI's write-only input avoids placing it in the AzAPI resource body and plan output, but the AzureRM Application Insights resource may still keep its sensitive `connection_string` attribute in Terraform State. Protect State and plans as confidential. Local authentication is disabled and the project's ingestion and evaluation roles are scoped to the Application Insights component. Hosted agent identities need their own publisher role when hosted agents are introduced. Protected trace tables and workspace-scoped queries require additional, separately reviewed access.

## Cost implications

The connection and role assignment do not introduce a new billable resource. Trace ingestion and Log Analytics retention can increase monitoring charges; avoid collecting unnecessary prompts, responses, and personal data.

## References

- [Microsoft Foundry Entra authentication for trace ingestion](https://learn.microsoft.com/en-us/azure/foundry/observability/how-to/trace-ingestion-entra-authentication)
- [Microsoft Foundry evaluation permissions](https://learn.microsoft.com/en-us/azure/foundry/observability/how-to/evaluation-permissions)
- [Cognitive Services project connection 2025-06-01 resource schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.cognitiveservices/2025-06-01/accounts/projects/connections)
- [AzAPI resource documentation](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource)
- [AzureRM project connection with Entra ID](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/cognitive_account_project_connection_entra_id)
