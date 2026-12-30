terraform {
  backend "azurerm" {}
}

# Supply the trainer-approved backend resource group, storage account,
# container, and team-specific key to `terraform init`.
# Enable Entra/OIDC with use_azuread_auth=true and use_oidc=true.
# Azure Blob lease locking is enabled by the backend; never bypass a lock.
