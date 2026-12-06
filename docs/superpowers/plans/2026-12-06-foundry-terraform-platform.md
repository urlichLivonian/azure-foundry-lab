# Microsoft Foundry Terraform Platform Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Extend the existing Terraform root into a modular, secure, cost-aware Microsoft Foundry lab foundation without changing its state address, provider selections, backend, or deployment workflows.

**Architecture:** Keep `infra/` as the root and preserve `azurerm_resource_group.ai_lab`. Add focused local modules for Foundry, Storage, Cosmos DB, Key Vault, and monitoring, then compose them through the current naming module. The first Foundry Project is created, but model deployment, Azure AI Search, Agent Service configuration, and runtime RBAC remain deferred.

**Tech Stack:** Terraform `>= 1.15.0`, AzureRM `~> 5.0`, Random `~> 3.0`, Azure/naming `0.4.4`, Terraform modules and validation.

---

## File map

| File | Responsibility |
| --- | --- |
| `infra/main.tf` | Preserve the existing resource group and naming module; compose the new local modules. |
| `infra/variables.tf` | Add a typed input for Log Analytics retention; keep the existing location input. |
| `infra/locals.tf` | Define consistent, non-sensitive resource tags. |
| `infra/outputs.tf` | Preserve `resource_group_name`; expose only non-secret IDs, endpoints, and identity principal IDs. |
| `infra/modules/foundry/{main,variables,outputs}.tf` | Foundry Account and its first Project, each with a separate system-assigned identity. |
| `infra/modules/storage/{main,variables,outputs}.tf` | Secure Storage Account; no shared keys, anonymous blob access, containers, or role assignments. |
| `infra/modules/cosmosdb/{main,variables,outputs}.tf` | Single-region NoSQL Serverless account with local auth disabled and no account-level throughput cap. |
| `infra/modules/keyvault/{main,variables,outputs}.tf` | RBAC-authorized Key Vault with soft delete and purge protection. |
| `infra/modules/monitoring/{main,variables,outputs}.tf` | Log Analytics Workspace, workspace-based Application Insights, and selected diagnostic settings. |
| `infra/terraform.tfvars.example` | Placeholder-only sample inputs; no tenant, subscription, resource, or secret values. |
| `infra/README.md` | Module usage, security posture, deferred scope, validation commands, and cost/deletion notes. |
| `docs/adr/0001-foundry-lab-networking-and-service-scope.md` | Proposed ADR documenting the user-selected public endpoint posture and deferred Agent Service scope. |
| `README.md` | Link to the infrastructure guide and describe the current foundation without claiming Agent Service is enabled. |
| `.gitignore` | Ignore saved Terraform plan files in addition to the existing state and local-data rules. |
| `docs/superpowers/specs/2026-12-06-foundry-terraform-platform-design.md` | Preserve the approved Serverless/no-cap decision and document the unresolved Microsoft documentation conflict. |
| `docs/superpowers/plans/2026-12-06-foundry-terraform-platform.md` | Track the documentation conflict, decision, and Task 8 documentation completion. |

## Task 1: Add root inputs and shared tags

**Files:**
- Modify: `infra/variables.tf`
- Modify: `infra/locals.tf`

- [ ] **Step 1: Add the typed, validated inputs**

Keep the existing `location` variable unchanged. Add:

```hcl
variable "log_analytics_retention_days" {
  description = "Number of days to retain Log Analytics data."
  type        = number
  default     = 30

  validation {
    condition     = var.log_analytics_retention_days >= 30 && var.log_analytics_retention_days <= 730
    error_message = "Log Analytics retention must be between 30 and 730 days."
  }
}
```

- [ ] **Step 2: Define common tags**

In `infra/locals.tf`, define:

```hcl
locals {
  common_tags = {
    project     = "azure-foundry-lab"
    environment = "lab"
    managed_by  = "terraform"
  }
}
```

Do not include account, subscription, tenant, or personal identifiers.

- [ ] **Step 3: Format the changed root files**

Run: `terraform fmt infra`

Expected: Terraform formats the root Terraform files and exits successfully.

## Task 2: Create the Foundry module

**Files:**
- Create: `infra/modules/foundry/variables.tf`
- Create: `infra/modules/foundry/main.tf`
- Create: `infra/modules/foundry/outputs.tf`

- [ ] **Step 1: Define the module interface**

In `variables.tf`, declare:

```hcl
variable "name" {
  description = "Name of the Microsoft Foundry Account."
  type        = string
}

variable "project_name" {
  description = "Name of the first Microsoft Foundry Project."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Foundry Account."
  type        = string
}

variable "location" {
  description = "Azure region for the Foundry Account and Project."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Foundry resources."
  type        = map(string)
}
```

The root will pass the naming-module cognitive-account name and literal project name `default`.

- [ ] **Step 2: Create the Account and Project**

In `main.tf`, create:

```hcl
resource "azurerm_cognitive_account" "this" {
  name                  = var.name
  location              = var.location
  resource_group_name   = var.resource_group_name
  kind                  = "AIServices"
  sku_name              = "S0"
  custom_subdomain_name = var.name
  project_management_enabled = true

  local_auth_enabled            = false
  public_network_access_enabled = true

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}

resource "azurerm_cognitive_account_project" "this" {
  name                 = var.project_name
  location             = var.location
  cognitive_account_id = azurerm_cognitive_account.this.id

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}
```

Do not pass `resource_group_name` to the Project resource; its parent Account is identified by `cognitive_account_id`. Do not add model deployments, capability settings, connections, Search, or role assignments.
Keep `project_management_enabled = true`; the AzureRM account defaults this to false, but it is required for creating Foundry Projects.

- [ ] **Step 3: Expose safe outputs**

In `outputs.tf`, define these outputs:

```hcl
output "account_id" {
  description = "Resource ID of the Foundry Account."
  value       = azurerm_cognitive_account.this.id
}

output "project_id" {
  description = "Resource ID of the Foundry Project."
  value       = azurerm_cognitive_account_project.this.id
}

output "account_principal_id" {
  description = "Principal ID of the Foundry Account system-assigned identity."
  value       = azurerm_cognitive_account.this.identity[0].principal_id
}

output "project_principal_id" {
  description = "Principal ID of the Foundry Project system-assigned identity."
  value       = azurerm_cognitive_account_project.this.identity[0].principal_id
}
```

Identity principal IDs are non-secret identifiers; do not output credentials or connection strings.

- [ ] **Step 4: Format the module**

Run: `terraform fmt -recursive infra/modules/foundry`

Expected: Terraform formats the module files and exits successfully.

## Task 3: Create the Storage module

**Files:**
- Create: `infra/modules/storage/variables.tf`
- Create: `infra/modules/storage/main.tf`
- Create: `infra/modules/storage/outputs.tf`

- [ ] **Step 1: Define the module interface**

In `variables.tf`, declare:

```hcl
variable "name" {
  description = "Name of the Storage Account."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Storage Account."
  type        = string
}

variable "location" {
  description = "Azure region for the Storage Account."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Storage Account."
  type        = map(string)
}
```

- [ ] **Step 2: Configure the Storage Account securely**

In `main.tf`, create:

```hcl
resource "azurerm_storage_account" "this" {
  name                            = var.name
  resource_group_name             = var.resource_group_name
  location                        = var.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  public_network_access           = "Enabled"

  tags = var.tags
}
```

Do not create a container, access key, SAS token, or data-plane role assignment in this phase.

- [ ] **Step 3: Expose only required outputs**

In `outputs.tf`, define:

```hcl
output "storage_account_id" {
  description = "Resource ID of the Storage Account."
  value       = azurerm_storage_account.this.id
}

output "storage_account_name" {
  description = "Name of the Storage Account."
  value       = azurerm_storage_account.this.name
}

output "primary_blob_endpoint" {
  description = "Primary Blob endpoint of the Storage Account."
  value       = azurerm_storage_account.this.primary_blob_endpoint
}

output "blob_service_id" {
  description = "Resource ID of the Storage Account Blob service."
  value       = "${azurerm_storage_account.this.id}/blobServices/default"
}
```

Do not output keys or connection strings.

- [ ] **Step 4: Format the module**

Run: `terraform fmt -recursive infra/modules/storage`

Expected: Terraform formats the module files and exits successfully.

## Task 4: Create the Cosmos DB module

**Files:**
- Create: `infra/modules/cosmosdb/variables.tf`
- Create: `infra/modules/cosmosdb/main.tf`
- Create: `infra/modules/cosmosdb/outputs.tf`

- [ ] **Step 1: Define the module interface**

In `variables.tf`, declare required string inputs `name`, `resource_group_name`, and `location`, plus the tags map:

```hcl
variable "name" {
  description = "Name of the Cosmos DB account."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Cosmos DB account."
  type        = string
}

variable "location" {
  description = "Single Azure region for the Cosmos DB account."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Cosmos DB account."
  type        = map(string)
}
```

- [ ] **Step 2: Configure a single-region Serverless account**

In `main.tf`, create:

```hcl
resource "azurerm_cosmosdb_account" "this" {
  name                       = var.name
  location                   = var.location
  resource_group_name        = var.resource_group_name
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  local_authentication_enabled  = false
  public_network_access_enabled = true

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = var.location
    failover_priority = 0
  }

  capabilities {
    name = "EnableServerless"
  }

  tags = var.tags
}
```

Do not set an account-level throughput limit. Retain the user's reaffirmed Cosmos DB NoSQL Serverless/no-cap decision. The current [Foundry Standard Agent Setup documentation](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup) requires at least 3000 RU/s total throughput while also stating that Serverless is supported; the [Cosmos DB total-throughput-limit documentation](https://learn.microsoft.com/en-us/azure/cosmos-db/limit-total-account-throughput) says account-level limits are unavailable on Serverless. Treat this as an unresolved documentation conflict; neither page overrides the other. Do not claim verified Agent Service readiness until the conflict is reconciled or a separate architecture change is explicitly approved. Do not add provisioned-throughput databases/containers, multi-region failover, or role assignments.

- [ ] **Step 3: Expose safe outputs**

In `outputs.tf`, define:

```hcl
output "account_id" {
  description = "Resource ID of the Cosmos DB account."
  value       = azurerm_cosmosdb_account.this.id
}

output "account_name" {
  description = "Name of the Cosmos DB account."
  value       = azurerm_cosmosdb_account.this.name
}

output "endpoint" {
  description = "Endpoint of the Cosmos DB account."
  value       = azurerm_cosmosdb_account.this.endpoint
}
```

Do not output keys, connection strings, or secrets.

- [ ] **Step 4: Format the module**

Run: `terraform fmt -recursive infra/modules/cosmosdb`

Expected: Terraform formats the module files and exits successfully.

## Task 5: Create the Key Vault module

**Files:**
- Create: `infra/modules/keyvault/variables.tf`
- Create: `infra/modules/keyvault/main.tf`
- Create: `infra/modules/keyvault/outputs.tf`

- [ ] **Step 1: Define the module interface**

In `variables.tf`, declare:

```hcl
variable "name" {
  description = "Name of the Key Vault."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Key Vault."
  type        = string
}

variable "location" {
  description = "Azure region for the Key Vault."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID used by the Key Vault."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Key Vault."
  type        = map(string)
}
```

- [ ] **Step 2: Create the RBAC-enabled vault**

In `main.tf`, create:

```hcl
resource "azurerm_key_vault" "this" {
  name                       = var.name
  location                   = var.location
  resource_group_name        = var.resource_group_name
  tenant_id                  = var.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  public_network_access_enabled = true

  tags = var.tags
}
```

- [ ] **Step 3: Expose safe outputs**

In `outputs.tf`, define:

```hcl
output "key_vault_id" {
  description = "Resource ID of the Key Vault."
  value       = azurerm_key_vault.this.id
}

output "key_vault_name" {
  description = "Name of the Key Vault."
  value       = azurerm_key_vault.this.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault."
  value       = azurerm_key_vault.this.vault_uri
}
```

Do not create or expose secrets.

- [ ] **Step 4: Format the module**

Run: `terraform fmt -recursive infra/modules/keyvault`

Expected: Terraform formats the module files and exits successfully.

## Task 6: Create monitoring and selected diagnostics

**Files:**
- Create: `infra/modules/monitoring/variables.tf`
- Create: `infra/modules/monitoring/main.tf`
- Create: `infra/modules/monitoring/outputs.tf`

- [ ] **Step 1: Define inputs for the workspace and diagnostic targets**

In `variables.tf`, declare required string inputs `workspace_name`, `application_insights_name`, `resource_group_name`, and `location`; a validated numeric `retention_in_days`; and a `tags` map:

```hcl
variable "workspace_name" {
  description = "Name of the Log Analytics Workspace."
  type        = string
}

variable "application_insights_name" {
  description = "Name of the Application Insights component."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing monitoring resources."
  type        = string
}

variable "location" {
  description = "Azure region for monitoring resources."
  type        = string
}

variable "retention_in_days" {
  description = "Log Analytics data retention period."
  type        = number

  validation {
    condition     = var.retention_in_days >= 30 && var.retention_in_days <= 730
    error_message = "Log Analytics retention must be between 30 and 730 days."
  }
}

variable "tags" {
  description = "Tags applied to monitoring resources."
  type        = map(string)
}
```

Add diagnostic targets with this type:

```hcl
variable "diagnostic_targets" {
  description = "Resources and explicitly selected log categories sent to Log Analytics."
  type = map(object({
    resource_id    = string
    log_categories = set(string)
  }))
  default = {}
}
```

Keep the module independent of the Azure resource modules.

- [ ] **Step 2: Create Log Analytics and Application Insights**

In `main.tf`, create:

```hcl
resource "azurerm_log_analytics_workspace" "this" {
  name                = var.workspace_name
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.retention_in_days
  local_authentication_enabled = false
  tags                = var.tags
}

resource "azurerm_application_insights" "this" {
  name                = var.application_insights_name
  location            = var.location
  resource_group_name = var.resource_group_name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.this.id
  local_authentication_enabled = false
  tags                = var.tags
}
```

Do not output the Application Insights connection string or instrumentation key.

- [ ] **Step 3: Configure only the selected diagnostic categories**

For each supplied target, add this data source and resource pattern to `main.tf`:

```hcl
data "azurerm_monitor_diagnostic_categories" "target" {
  for_each    = var.diagnostic_targets
  resource_id = each.value.resource_id
}

resource "azurerm_monitor_diagnostic_setting" "target" {
  for_each                   = var.diagnostic_targets
  name                       = "diag-${each.key}"
  target_resource_id         = each.value.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  dynamic "enabled_log" {
    for_each = each.value.log_categories
    content {
      category = enabled_log.value
    }
  }

  lifecycle {
    precondition {
      condition = length(setsubtract(
        each.value.log_categories,
        toset(data.azurerm_monitor_diagnostic_categories.target[each.key].log_category_types)
      )) == 0
      error_message = "A requested diagnostic log category is not supported by the target resource."
    }
  }
}
```

Configure only Cosmos DB `DataPlaneRequests`, Key Vault `AuditEvent`, and Blob service `StorageRead`, `StorageWrite`, and `StorageDelete`. Do not enable all logs or capture Foundry prompts/responses.

- [ ] **Step 4: Expose safe monitoring outputs**

In `outputs.tf`, define:

```hcl
output "workspace_id" {
  description = "Resource ID of the Log Analytics Workspace."
  value       = azurerm_log_analytics_workspace.this.id
}

output "application_insights_id" {
  description = "Resource ID of the Application Insights component."
  value       = azurerm_application_insights.this.id
}
```

Do not output telemetry connection strings or keys.

- [ ] **Step 5: Format the module**

Run: `terraform fmt -recursive infra/modules/monitoring`

Expected: Terraform formats the module files and exits successfully.

## Task 7: Compose modules in the existing Terraform root

**Files:**
- Modify: `infra/main.tf`
- Modify: `infra/outputs.tf`
- Modify: `infra/locals.tf`

- [ ] **Step 1: Preserve the existing resource address**

Keep `random_string.random`, `module.naming`, and `azurerm_resource_group.ai_lab` at their current addresses. Do not rename or move the resource group, and do not modify backend/provider constraints or the lock file.

- [ ] **Step 2: Add module calls using existing names**

Use the existing naming module outputs: `cognitive_account.name`, `storage_account.name`, `cosmosdb_account.name`, `key_vault.name`, `log_analytics_workspace.name`, and `application_insights.name`. Pass the current resource group name, `var.location`, and `local.common_tags`. Set the Foundry project name to `default`; pass `var.log_analytics_retention_days` to the monitoring module.

- [ ] **Step 3: Add the root module composition**

Add the tenant lookup and module calls below to `infra/main.tf`, preserving the existing `random_string`, `module.naming`, and resource-group blocks. Use the existing module outputs for resource names.

```hcl
data "azurerm_client_config" "current" {}

module "foundry" {
  source              = "./modules/foundry"
  name                = module.naming.cognitive_account.name
  project_name        = "default"
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = var.location
  tags                = local.common_tags
}

module "storage" {
  source              = "./modules/storage"
  name                = module.naming.storage_account.name
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = var.location
  tags                = local.common_tags
}

module "cosmosdb" {
  source                = "./modules/cosmosdb"
  name                  = module.naming.cosmosdb_account.name
  resource_group_name   = azurerm_resource_group.ai_lab.name
  location              = var.location
  tags                  = local.common_tags
}

module "keyvault" {
  source              = "./modules/keyvault"
  name                = module.naming.key_vault.name
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = var.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  tags                = local.common_tags
}

module "monitoring" {
  source                    = "./modules/monitoring"
  workspace_name            = module.naming.log_analytics_workspace.name
  application_insights_name = module.naming.application_insights.name
  resource_group_name       = azurerm_resource_group.ai_lab.name
  location                  = var.location
  retention_in_days         = var.log_analytics_retention_days
  tags                      = local.common_tags
  diagnostic_targets = {
    cosmosdb = {
      resource_id    = module.cosmosdb.account_id
      log_categories = ["DataPlaneRequests"]
    }
    keyvault = {
      resource_id    = module.keyvault.key_vault_id
      log_categories = ["AuditEvent"]
    }
    storage_blob = {
      resource_id    = module.storage.blob_service_id
      log_categories = ["StorageRead", "StorageWrite", "StorageDelete"]
    }
  }
}
```

- [ ] **Step 4: Preserve and extend root outputs**

Keep the existing `resource_group_name` output unchanged and add:

```hcl
output "foundry_account_id" {
  description = "Resource ID of the Foundry Account."
  value       = module.foundry.account_id
}

output "foundry_project_id" {
  description = "Resource ID of the Foundry Project."
  value       = module.foundry.project_id
}

output "foundry_account_principal_id" {
  description = "Principal ID of the Foundry Account identity."
  value       = module.foundry.account_principal_id
}

output "foundry_project_principal_id" {
  description = "Principal ID of the Foundry Project identity."
  value       = module.foundry.project_principal_id
}

output "storage_account_id" {
  description = "Resource ID of the Storage Account."
  value       = module.storage.storage_account_id
}

output "storage_blob_endpoint" {
  description = "Primary Blob endpoint of the Storage Account."
  value       = module.storage.primary_blob_endpoint
}

output "cosmosdb_account_id" {
  description = "Resource ID of the Cosmos DB account."
  value       = module.cosmosdb.account_id
}

output "cosmosdb_endpoint" {
  description = "Endpoint of the Cosmos DB account."
  value       = module.cosmosdb.endpoint
}

output "key_vault_id" {
  description = "Resource ID of the Key Vault."
  value       = module.keyvault.key_vault_id
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics Workspace."
  value       = module.monitoring.workspace_id
}
```

Never output secrets, keys, or connection strings.

## Task 8: Document the architecture and safe operation

**Files:**
- Create: `infra/terraform.tfvars.example`
- Create: `infra/README.md`
- Create: `docs/adr/0001-foundry-lab-networking-and-service-scope.md`
- Modify: `README.md`
- Modify: `.gitignore`
- Modify: `docs/superpowers/specs/2026-12-06-foundry-terraform-platform-design.md`
- Modify: `docs/superpowers/plans/2026-12-06-foundry-terraform-platform.md`

- [x] **Step 1: Add placeholder-only example inputs**

Create `infra/terraform.tfvars.example` containing only:

```hcl
location = "swedencentral"
log_analytics_retention_days = 30
```

Do not include tenant IDs, subscription IDs, real resource names, credentials, or environment-specific values.

- [x] **Step 2: Document the infrastructure root**

In `infra/README.md`, document the existing `infra/` root, preserved `azurerm_resource_group.ai_lab` address and `resource_group_name` output, and the five module responsibilities: Foundry Account/Default Project with separate system identities; Storage; Cosmos NoSQL Serverless; RBAC Key Vault; and Log Analytics/Application Insights with selected diagnostics. State that Agent Service Standard Setup is incomplete and unverified; Search, model deployment, capability settings, and runtime RBAC are deferred, and no runtime RBAC assignments are provisioned.

Document Entra-based local Azure CLI and backend authentication; no secret/key outputs; disabled Storage shared-key access and local authentication where configured; Key Vault Azure RBAC; and the user's public-network/no-firewall choice as an internet-reachable exposure, not a secure default. List only Cosmos `DataPlaneRequests`, Key Vault `AuditEvent`, and Blob `StorageRead`, `StorageWrite`, and `StorageDelete`; explicitly exclude all-category defaults and Foundry prompt/response logs. Explain recurring costs, Serverless's lack of a hard throughput or spending cap, the unresolved Cosmos/Foundry documentation conflict and the user's confirmed choice to keep Serverless without a cap, and these operational/privacy caveats:

- The current Standard Agent Setup documentation says capability settings cannot be updated on an existing Foundry Project; adding them later may require deletion/recreation, potentially affecting project identity/resource IDs and project data. Keep Agent Service deferred and treat recreation as a potentially destructive, separately reviewed lifecycle change.
- AzureRM 5.16.0 defaults `recover_soft_deleted_key_vaults = true`; creating a matching soft-deleted Key Vault attempts recovery, so prior contents may reappear. Purge protection prevents purging until the configured retention expires (90 days here).
- Selected Blob logs can include `RequesterUpn`, requester object/tenant IDs, `CallerIpAddress`, `Uri`, `ObjectKey`, and source/destination URIs. Treat Log Analytics data as potentially sensitive/personal, restrict workspace data access with least privilege, and use the minimum necessary configurable retention (30-day example). State that Terraform does not assign workspace data roles.

Include the relevant sources: [Standard Agent Setup](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/standard-agent-setup), [AzureRM 5.16.0 features block](https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/v5.16.0/website/docs/guides/features-block.html.markdown), and [StorageBlobLogs schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/storagebloblogs).

Include example defaults and the safe local commands: `terraform fmt -recursive -check`, `terraform -chdir=infra init -backend=false`, `terraform -chdir=infra validate`, `tflint`, and `git diff --check`. Do not claim that TFLint is installed or succeeds.

- [x] **Step 3: Add a Proposed ADR**

Create an ADR with status `Proposed`, covering context, decision, alternatives, consequences, security, cost, and references. Record public network access without firewalls as the selected user posture, not as the recommended secure default. Include both current Microsoft Learn statements about Cosmos throughput: the Foundry Agent Service page's minimum 3000 RU/s total throughput requirement alongside its support for both provisioned and Serverless modes, and the Cosmos throughput-limit page's statement that account limits are unavailable on Serverless. State that this documentation conflict remains unresolved, and that the user explicitly reconfirmed retaining Serverless without a cap. Do not claim complete Agent Service readiness; defer Agent Service, Search, model deployment, capability configuration, and runtime RBAC until the docs are reconciled or a separate architecture change is explicitly approved. Do not mark the ADR accepted without explicit user approval.

- [x] **Step 4: Update the repository README**

Link to `infra/README.md`, summarize the five modules, and explicitly state that Agent Service Standard Setup is incomplete and unverified while prerequisites are deferred and the Cosmos documentation conflict remains unresolved. In the Repository Structure listing show only the existing `foundry`, `storage`, `cosmosdb`, `keyvault`, and `monitoring` modules; do not list Search or identity modules.

- [x] **Step 5: Ignore saved Terraform Plans**

Add both `tfplan` and `*.tfplan` to `.gitignore`. Keep every existing ignore, including the state and local `.tfvars` rules.

- [x] **Step 6: Update the approved spec and this plan**

Keep the spec status `Approved by user`. Record the unresolved conflict between the two official Microsoft pages, the user's reaffirmed Serverless/no-cap decision, and the prohibition on claiming complete Agent Service readiness until reconciled or separately redesigned and approved. Add the Cosmos throughput-limit article to the spec references. Keep the Task 8 file list and checklist consistent with these documentation changes; do not change the Terraform mode or add a throughput cap.

- [x] **Step 7: Review documentation changes**

Review the changed documentation and run only `git diff --check` for this documentation-only task. Do not run Terraform validation, cloud operations, plan/apply/destroy, state operations, or deployment for Task 8.

## Task 9: Validate locally without cloud operations

**Files:**
- Validate: all changed Terraform and documentation files

- [ ] **Step 1: Format-check Terraform**

Run: `terraform fmt -recursive -check`

Expected: exit code 0 and no formatting changes required.

- [ ] **Step 2: Initialize with the remote backend disabled**

Run: `terraform -chdir=infra init -backend=false`

Expected: initialization succeeds using the existing provider lock selection. Do not update provider constraints or `.terraform.lock.hcl` merely to make validation pass.

- [ ] **Step 3: Validate Terraform configuration**

Run: `terraform -chdir=infra validate`

Expected: `Success! The configuration is valid.`

- [ ] **Step 4: Run configured lint and whitespace checks**

Run: `tflint` from the repository root, followed by `git diff --check`.

Expected: no lint errors and no whitespace errors. Report unavailable tools or baseline failures without claiming success.

- [ ] **Step 5: Review the final diff and operational boundaries**

Inspect `git diff --check` and the complete diff; confirm the resource group address, provider constraints, backend, lock file, and workflows are unchanged. Confirm that no plan/apply/destroy/state operation, Azure provisioning, commit, push, or deployment was performed.

## Self-review against the approved design

- The five approved modules and the current `infra/` root are covered by Tasks 2–7.
- Existing state address, provider constraints, backend, workflows, and `resource_group_name` output are explicitly preserved.
- Public networking/no firewall, identity-oriented access, selected diagnostics, no prompt/response logs, cost/deletion notes, and placeholder-only examples are covered by Tasks 1, 3–8.
- Future Foundry Project capability configuration may require potentially destructive deletion/recreation that affects project IDs and data; Agent Service remains deferred.
- AzureRM 5.16.0 soft-deleted Key Vault recovery behavior, possible prior-content restoration, and purge-protection retention are accurately documented without changing provider settings.
- Blob log privacy fields, least-privilege workspace data access, minimum necessary retention, and the absence of workspace data-role assignments are documented without changing diagnostic categories or retention defaults.
- The Cosmos Serverless configuration does not claim or configure an account-level throughput/spending cap.
- The Foundry Standard Agent Setup page's 3000 RU/s requirement and its Serverless support statement conflict with the Cosmos throughput-limit page's unavailability statement for Serverless account caps. This conflict is described as unresolved, not as one page overriding the other.
- The user's reaffirmed decision is to retain Cosmos NoSQL Serverless without an account-level throughput cap. Search, model deployment, Agent Service capability configuration, and runtime RBAC remain deferred; the foundation does not claim verified Agent Service Standard Setup readiness.
- Task 8 adds both the approved spec and this plan to its documentation scope and marks documentation steps complete only after review and `git diff --check`.
- Validation uses only local formatting, backend-disabled initialization, validation, lint, and diff checks; no Azure deployment or Terraform plan is permitted.
- The only unresolved operational action is a future, separately approved deployment after per-service regional availability and the Cosmos documentation conflict and Agent Service prerequisites are revalidated.

