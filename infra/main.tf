############################################################
#  CONTAINER CITY — the city itself
#  RG · Log Analytics · ACR · Identity · Service Bus · Environment
############################################################

resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

locals {
  name = "${var.prefix}-${random_string.suffix.result}"
  # ACR names: alphanumeric only, globally unique
  acr_name = substr(replace("${var.prefix}${random_string.suffix.result}acr", "-", ""), 0, 50)
  # Vault names: 3-24 chars, alphanumeric only, globally unique
  key_vault_name = substr("kv${replace(local.name, "-", "")}", 0, 24)
}

# ---------------------------------------------------------- Key Vault (secret inventory)
data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "city" {
  name                = local.key_vault_name
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  rbac_authorization_enabled    = true
  soft_delete_retention_days    = 7
  purge_protection_enabled      = false
  public_network_access_enabled = true
  tags                          = var.tags
}

resource "azurerm_key_vault_secret" "servicebus_connection" {
  name         = "servicebus-connection"
  value        = azurerm_servicebus_namespace_authorization_rule.city.primary_connection_string
  key_vault_id = azurerm_key_vault.city.id

  depends_on = [azurerm_role_assignment.key_vault_secret_officer]
}

resource "azurerm_role_assignment" "key_vault_secret_officer" {
  scope                = azurerm_key_vault.city.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "key_vault_secrets_user" {
  scope                = azurerm_key_vault.city.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.city.principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [azurerm_user_assigned_identity.city]
}

resource "azurerm_resource_group" "city" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = var.tags
}

# ---------------------------------------------------------- observability
resource "azurerm_log_analytics_workspace" "city" {
  name                = "log-${local.name}"
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_application_insights" "city" {
  name                = "appi-${local.name}"
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.city.id
  tags                = var.tags
}

# ---------------------------------------------------------- registry ("Elige personaje")
resource "azurerm_container_registry" "city" {
  name                = local.acr_name
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  sku                 = "Basic"
  admin_enabled       = false # no passwords: apps pull with a managed identity
  tags                = var.tags
}

# Identity shared by the apps to pull images (AcrPull)
resource "azurerm_user_assigned_identity" "city" {
  name                = "id-${local.name}"
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  tags                = var.tags
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                = azurerm_container_registry.city.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.city.principal_id
  principal_type       = "ServicePrincipal"
}

# RBAC propagation can take a minute; avoid "image pull unauthorized" on first deploy
resource "time_sleep" "rbac" {
  depends_on      = [azurerm_role_assignment.acr_pull]
  create_duration = "60s"
}

# ---------------------------------------------------------- Service Bus (the "police scanner")
resource "azurerm_servicebus_namespace" "city" {
  name                = "sb-${local.name}"
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name
  sku                 = "Basic"
  tags                = var.tags
}

resource "azurerm_servicebus_queue" "heists" {
  name         = var.heist_queue_name
  namespace_id = azurerm_servicebus_namespace.city.id
}

# Demo shortcut: one SAS rule stored in Key Vault and resolved by Container Apps.
# Production: use managed identity (custom_scale_rule.identity_id + Azure Service Bus Data roles).
resource "azurerm_servicebus_namespace_authorization_rule" "city" {
  name         = "container-city"
  namespace_id = azurerm_servicebus_namespace.city.id
  listen       = true
  send         = true
  manage       = true # needed by dispatch to read the queue depth (wanted level)
}

# ---------------------------------------------------------- Container Apps Environment ("Safe House")
resource "azurerm_container_app_environment" "city" {
  name                = "cae-${local.name}"
  location            = azurerm_resource_group.city.location
  resource_group_name = azurerm_resource_group.city.name

  # azurerm 5.x: logs_destination must be explicit to send logs to Log Analytics
  logs_destination           = "log-analytics"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.city.id

  # Workload profiles environment with the serverless Consumption profile
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  tags = var.tags
}
