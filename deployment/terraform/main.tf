module "naming" {
  source  = "registry.terraform.io/azure/naming/azurerm"
  version = "0.4.3"
  suffix = [
    "copilot-metrics",
    var.environment,
    var.location_suffix,
  ]
}

locals {
  namespace        = "sai-copilot-metrics-prod"
  key_vault_name   = "kv-copilot-metrics-prod"
  sai-admins-group = "b9fb11ae-bb3c-47b8-8e52-df5a14e88157" # sga-gaia_sai-admins
  tags = {
    "ServiceOwner" = "AD-SAI-UIS"
  }
}

resource "kubernetes_namespace" "namespace" {
  metadata {
    name = local.namespace
  }
}

resource "azurerm_resource_group" "rg" {
  location = var.resource_group_location
  name     = module.naming.resource_group.name
  tags     = local.tags
}

module "aks_workload_identity" {
  source = "git::git@github.com:gaia-nxt/terraform-modules.git?ref=aks/workload-identity/v1.0.2"

  location                 = azurerm_resource_group.rg.location
  resource_group_name      = azurerm_resource_group.rg.name
  cluster_resource_group   = data.terraform_remote_state.base_infra.outputs.base_infra.aks_cluster_rg
  cluster_name             = data.terraform_remote_state.base_infra.outputs.base_infra.aks_cluster_name
  cluster_namespace        = kubernetes_namespace.namespace.metadata[0].name
  service_name             = local.namespace
  k8s_service_account_name = "copilot-metrics-sa"
}

data "azurerm_subnet" "private_endpoints" {
  resource_group_name  = data.terraform_remote_state.base_infra.outputs.base_infra.vnet_rg
  virtual_network_name = data.terraform_remote_state.base_infra.outputs.base_infra.vnet_name
  name                 = data.terraform_remote_state.base_infra.outputs.base_infra.vnet_private_endpoint_subnet_name
}

module "keyvault" {
  source  = "Azure/avm-res-keyvault-vault/azurerm"
  version = "0.10.1"

  location            = azurerm_resource_group.rg.location
  name                = local.key_vault_name
  resource_group_name = azurerm_resource_group.rg.name
  tenant_id           = data.azurerm_client_config.current.tenant_id

  private_endpoints = {
    primary = {
      subnet_resource_id = data.azurerm_subnet.private_endpoints.id
      private_dns_zone_resource_ids = [
        data.terraform_remote_state.base_infra.outputs.base_infra.private_dns_zone_resource_ids.azure_key_vault
      ]
      tags = local.tags
    }
  }

  role_assignments = {
    workload_identity_kv_secrets_user = {
      role_definition_id_or_name = "Key Vault Secrets User"
      principal_id               = module.aks_workload_identity.managed_identity_principal_id
    }
    terraform_kv_secrets_officer = {
      role_definition_id_or_name = "Key Vault Secrets Officer"
      principal_id               = data.azurerm_client_config.current.object_id
    }
    admins_kv_secrets_officer = {
      role_definition_id_or_name = "Key Vault Secrets Officer"
      principal_id               = local.sai-admins-group
    }
  }

  network_acls = {
    default_action = "Allow"
    bypass         = "AzureServices"
  }

  public_network_access_enabled = true

  tags = local.tags
}

resource "random_password" "session_password" {
  length  = 48
  special = false
}

resource "azurerm_key_vault_secret" "session_password" {
  name         = "copilot-metrics-session-password"
  value        = random_password.session_password.result
  key_vault_id = module.keyvault.resource_id
  depends_on   = [module.keyvault]
}

resource "azurerm_key_vault_secret" "github_token" {
  name         = "copilot-metrics-github-token"
  value        = "PLACEHOLDER"
  key_vault_id = module.keyvault.resource_id
  depends_on   = [module.keyvault]

  lifecycle { ignore_changes = [value] }
}

resource "azurerm_key_vault_secret" "oidc_client_secret" {
  name         = "copilot-metrics-oidc-client-secret"
  value        = "PLACEHOLDER"
  key_vault_id = module.keyvault.resource_id
  depends_on   = [module.keyvault]

  lifecycle { ignore_changes = [value] }
}
