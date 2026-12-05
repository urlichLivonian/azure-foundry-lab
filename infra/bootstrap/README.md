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
