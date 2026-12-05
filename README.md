# azure-foundry-lab

## Python (3.13 via pyenv, `.venv`)

```sh
pyenv install 3.13   # if not installed; version pinned in .python-version
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

## Terraform (>= 1.15, azurerm provider)

```sh
cd terraform
terraform init
terraform plan -var subscription_id=<id>
```
