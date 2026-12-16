terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.63.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.0.0, < 3.0.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  backend "azurerm" {}

  required_version = "~> 1.9"
}

provider "azurerm" {
  features {}
  subscription_id     = var.subscription_id
  storage_use_azuread = true
}

data "azurerm_client_config" "current" {}

data "terraform_remote_state" "base_infra" {
  backend = "azurerm"
  config = {
    resource_group_name  = "rg-tf"
    storage_account_name = "strnxtgaiatfstate"
    container_name       = "tfstate"
    key                  = "terraform.tfstate"
    subscription_id      = "5995bc67-55d3-47a8-942f-ae21f6a515a5"
    use_azuread_auth     = true
  }
}

provider "kubernetes" {
  host                   = "https://${data.terraform_remote_state.base_infra.outputs.base_infra.aks_cluster_fqdn}"
  cluster_ca_certificate = base64decode(data.terraform_remote_state.base_infra.outputs.base_infra.aks_cluster_ca_certificate)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "kubelogin"
    args = [
      "get-token",
      "--login", "azurecli",
      "--environment", "AzurePublicCloud",
      "--tenant-id", data.azurerm_client_config.current.tenant_id,
      "--server-id", "6dae42f8-4368-4678-94ff-3960e28e3630",
    ]
  }
}
