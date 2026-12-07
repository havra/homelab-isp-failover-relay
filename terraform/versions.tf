terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
  }
  # Remote state (Azure AD auth, no storage keys). See README "Remote state".
  backend "azurerm" {
    resource_group_name  = "example-tfstate-rg"
    storage_account_name = "exampletfstate"
    container_name       = "tfstate"
    key                  = "example-failover.tfstate"
    use_azuread_auth     = true
    use_oidc             = true
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}
