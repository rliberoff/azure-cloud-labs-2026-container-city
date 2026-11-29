output "resource_group" {
  value = azurerm_resource_group.city.name
}

output "environment" {
  value = azurerm_container_app_environment.city.name
}

output "environment_domain" {
  value = azurerm_container_app_environment.city.default_domain
}

output "acr_name" {
  value = azurerm_container_registry.city.name
}

output "key_vault_name" {
  description = "Key Vault that stores the Service Bus connection string."
  value       = azurerm_key_vault.city.name
}

output "key_vault_secret_id" {
  description = "Versionless Secret ID resolved by Container Apps."
  value       = azurerm_key_vault_secret.servicebus_connection.versionless_id
  sensitive   = true
}

output "acr_login_server" {
  value = azurerm_container_registry.city.login_server
}

output "servicebus_namespace" {
  value = azurerm_servicebus_namespace.city.name
}

output "queue" {
  value = azurerm_servicebus_queue.heists.name
}

output "log_analytics_workspace_id" {
  description = "Workspace ID used for KQL queries and Container Apps diagnostics."
  value       = azurerm_log_analytics_workspace.city.workspace_id
}

output "application_insights_name" {
  description = "Application Insights component linked to the Log Analytics workspace."
  value       = azurerm_application_insights.city.name
}

output "application_insights_connection_string" {
  description = "Connection string for future SDK or OpenTelemetry instrumentation."
  value       = azurerm_application_insights.city.connection_string
  sensitive   = true
}

output "hud_url" {
  value = "https://${azurerm_container_app.hud.ingress[0].fqdn}"
}

output "dispatch_internal_fqdn" {
  description = "Note the .internal. segment: not reachable from the internet."
  value       = azurerm_container_app.dispatch.ingress[0].fqdn
}
