############################################################
#  THE CITY — three container apps
#   hud       external ingress · HTTP scaling · Multiple revisions
#   dispatch  internal ingress (service-to-service)
#   crew      no ingress · KEDA azure-servicebus · scale to zero
############################################################

locals {
  sb_secret_name = "servicebus-connection"
}

# ---------------------------------------------------------- HUD ("Tu primer vehículo")
resource "azurerm_container_app" "hud" {
  name                         = "hud"
  container_app_environment_id = azurerm_container_app_environment.city.id
  resource_group_name          = azurerm_resource_group.city.name
  revision_mode                = "Multiple" # needed for traffic splitting (90/10)
  workload_profile_name        = "Consumption"
  max_inactive_revisions       = 10
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.city.id]
  }

  registry {
    server   = azurerm_container_registry.city.login_server
    identity = azurerm_user_assigned_identity.city.id
  }

  ingress {
    external_enabled = true
    target_port      = 8080
    transport        = "auto"

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas                = 1 # always warm for the demo (set 0 to see HTTP scale to zero)
    max_replicas                = 10
    revision_suffix             = "v1"
    polling_interval_in_seconds = 10
    cooldown_period_in_seconds  = 30

    http_scale_rule {
      name                = "traffic-jam"
      concurrent_requests = "10"
    }

    container {
      name   = "hud"
      image  = local.image["hud"]
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "DISPATCH_URL"
        value = "http://${azurerm_container_app.dispatch.name}"
      }
      env {
        name  = "VEHICLE"
        value = "Sedán gris de alquiler"
      }
      env {
        name  = "THEME"
        value = "night"
      }

      readiness_probe {
        transport = "HTTP"
        port      = 8080
        path      = "/healthz"
      }
      liveness_probe {
        transport = "HTTP"
        port      = 8080
        path      = "/healthz"
      }
    }
  }

  # The missions change revisions, env vars and traffic with the az CLI live on stage.
  # Terraform builds the city; it does not fight the players afterwards.
  lifecycle {
    ignore_changes = [
      template[0].revision_suffix,
      template[0].container[0].env,
      ingress[0].traffic_weight,
    ]
  }

  depends_on = [terraform_data.build, time_sleep.rbac]
}

# ---------------------------------------------------------- DISPATCH ("Call a friend")
resource "azurerm_container_app" "dispatch" {
  name                         = "dispatch"
  container_app_environment_id = azurerm_container_app_environment.city.id
  resource_group_name          = azurerm_resource_group.city.name
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.city.id]
  }

  registry {
    server   = azurerm_container_registry.city.login_server
    identity = azurerm_user_assigned_identity.city.id
  }

  secret {
    name                = local.sb_secret_name
    key_vault_secret_id = azurerm_key_vault_secret.servicebus_connection.versionless_id
    identity            = azurerm_user_assigned_identity.city.id
  }

  ingress {
    external_enabled = false # INTERNAL: only reachable from inside the environment
    target_port      = 8080
    transport        = "auto"

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 1
    max_replicas = 3

    container {
      name   = "dispatch"
      image  = local.image["dispatch"]
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name        = "SERVICEBUS_CONNECTION"
        secret_name = local.sb_secret_name
      }
      env {
        name  = "QUEUE_NAME"
        value = azurerm_servicebus_queue.heists.name
      }
    }
  }

  depends_on = [terraform_data.build, time_sleep.rbac, azurerm_role_assignment.key_vault_secrets_user]
}

# ---------------------------------------------------------- CREW ("Wanted ★★★★★" + "Disappear from the cops")
resource "azurerm_container_app" "crew" {
  name                         = "crew"
  container_app_environment_id = azurerm_container_app_environment.city.id
  resource_group_name          = azurerm_resource_group.city.name
  revision_mode                = "Single" # event-driven (non-HTTP) scale rules -> single revision mode
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.city.id]
  }

  registry {
    server   = azurerm_container_registry.city.login_server
    identity = azurerm_user_assigned_identity.city.id
  }

  secret {
    name                = local.sb_secret_name
    key_vault_secret_id = azurerm_key_vault_secret.servicebus_connection.versionless_id
    identity            = azurerm_user_assigned_identity.city.id
  }

  template {
    min_replicas = 0 # scale to zero when the queue is empty
    max_replicas = var.crew_max_replicas

    polling_interval_in_seconds = 10 # KEDA checks the queue every 10 s (default 30)
    cooldown_period_in_seconds  = 60 # wait 60 s idle before going to zero (default 300)

    custom_scale_rule {
      name             = "wanted-level"
      custom_rule_type = "azure-servicebus"
      metadata = {
        queueName    = azurerm_servicebus_queue.heists.name
        namespace    = azurerm_servicebus_namespace.city.name
        messageCount = "10" # 1 crew member per 10 pending jobs
      }
      authentication {
        secret_name       = local.sb_secret_name
        trigger_parameter = "connection"
      }
    }

    container {
      name   = "crew"
      image  = local.image["crew"]
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name        = "SERVICEBUS_CONNECTION"
        secret_name = local.sb_secret_name
      }
      env {
        name  = "QUEUE_NAME"
        value = azurerm_servicebus_queue.heists.name
      }
      env {
        name  = "WORK_SECONDS"
        value = "3"
      }
    }
  }

  depends_on = [terraform_data.build, time_sleep.rbac, azurerm_role_assignment.key_vault_secrets_user]
}
