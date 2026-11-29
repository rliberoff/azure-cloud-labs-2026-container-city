# WEAPONS / INVENTORY · Secrets + environment variables
. "$PSScriptRoot/_city.ps1"
Mission 'INVENTORY' 'Secrets a nivel de app · env vars con secretRef · Key Vault references'

# Names only — values are never shown
Exec { az containerapp secret list -n crew -g $RG -o table }

# Secret metadata in Key Vault — value never shown
Exec { az keyvault secret show --vault-name $KV --name servicebus-connection --query "{name:name, enabled:attributes.enabled, created:attributes.created, versionlessUri:id}" -o table }

# Env vars: plain values vs secretRef
Exec { az containerapp show -n crew -g $RG --query "properties.template.containers[0].env" -o table }

# The KEDA scaler uses the SAME secret to read the queue
Exec { az containerapp show -n crew -g $RG --query "properties.template.scale.rules[0].custom.auth" -o table }

Write-Host @'

Key Vault in this lab:
  · The SAS connection string is stored as a Key Vault secret.
  · Container Apps resolves it with the shared managed identity.
  · The KEDA rule also receives the same app secret reference.

Production upgrade:
  · Replace the SAS rule with Azure Service Bus managed identity.
  · Assign Azure Service Bus Data Sender/Receiver roles.
  · KEDA: custom_scale_rule.identity_id + Azure RBAC.
'@ -ForegroundColor DarkGray
