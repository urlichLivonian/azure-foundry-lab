# Terraform backend setup

Create Azure Storage Account and Container for Terraform backend.

Example:

```sh
# 0. Set variables
random_suffix=$(openssl rand -hex 2)
workload="tfbackend"
environment="lab"
region="swedencentral"
region_short="swc"
sa_name="st${workload}${environment}${region_short}${random_suffix}"
sa_container="tf-backend"
rg_name="rg-${workload}-${environment}-${region_short}-${random_suffix}"

# 1. Create Resource Group
az group create --name $rg_name --location $region

# 2. Create Hardened Storage Account
az storage account create \
--name $sa_name \
--resource-group $rg_name \
--location $region \
--sku Standard_LRS \
--encryption-services blob \
--allow-blob-public-access false \
--allow-shared-key-access false \
--default-action Allow \
--https-only true \
--min-tls-version TLS1_2 \
--tags "environment=$environment"

# 3. Enable Versioning & Soft Delete for State Recovery
az storage account blob-service-properties update \
--account-name $sa_name \
--resource-group $rg_name \
--enable-versioning true \
--enable-delete-retention true \
--delete-retention-days 30 \
--enable-container-delete-retention true \
--container-delete-retention-days 30

# 4. Create Blob Container using Entra ID Auth
az storage container create \
--name $sa_container \
--account-name $sa_name \
--auth-mode login

# 5. Lock Resource Group against accidental deletion
az lock create \
--name "Lock-TFState" \
--lock-type CanNotDelete \
--resource-group $rg_name
```

## Initialize the lab Terraform configuration

After the backend resources exist, authenticate with Azure CLI and select the
intended subscription. Copy `infra/backend.tfvars.example` to
`infra/backend.tfvars` only if the latter does not already exist. Edit the
local copy and replace the placeholders with the backend storage account and
its resource group.

From the repository root, initialize Terraform with the local backend settings:

```sh
terraform -chdir=infra init -backend-config=backend.tfvars
```

The backend configuration file is separate from Terraform input variables and
is loaded only by `terraform init`. The resource group is required for Azure
DNS zone endpoint lookup only; standard endpoints do not need that lookup.

The backend uses Microsoft Entra ID authentication. The local identity needs
`Storage Blob Data Contributor` on the state container. The AzureRM provider
also needs `ARM_SUBSCRIPTION_ID` set to the intended subscription for plan and
apply. `infra/backend.tfvars` is ignored by Git; never commit it or publish its
values. Terraform also stores backend configuration in plaintext under
`infra/.terraform/` and in saved plan files; protect all three. Do not put
credentials in the backend configuration file.
