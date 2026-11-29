# Mision 5: Weapons / Inventory

**Script:** `missions/05-inventory-secrets.ps1`

## Objetivo

Relacionar secretos de Container Apps con variables de entorno y autenticacion de KEDA.

## Conceptos

- Los secretos se almacenan en el recurso de Container Apps.
- `secretRef` expone el valor como variable de entorno al contenedor.
- La misma conexion puede autenticarse al escalador KEDA.
- La CLI lista nombres, no valores.
- Key Vault almacena la cadena SAS y managed identity autoriza su lectura.

## Ejecutar

```powershell
pwsh missions/05-inventory-secrets.ps1
```

## Explicar

1. `secret list` muestra solo nombres.
2. `env` muestra cual variable usa `secretRef`.
3. La regla KEDA usa la misma referencia para consultar Service Bus.
4. Terraform evita mostrar el valor en el manifiesto; el secreto se rota sin reconstruir la imagen.

## Comandos manuales

```powershell
az containerapp secret list -n crew -g <resource-group> -o table
az keyvault secret show --vault-name <key-vault-name> --name servicebus-connection --query "{name:name,enabled:attributes.enabled,created:attributes.created}" -o table
az containerapp show -n crew -g <resource-group> --query properties.template.containers[0].env -o table
az containerapp show -n crew -g <resource-group> --query properties.template.scale.rules[0].custom.auth -o table
```

## Configuracion actual

- Terraform crea un Key Vault y el secreto `servicebus-connection`.
- `dispatch` y `crew` usan una `key_vault_secret_id` y una identidad asignada por usuario.
- El rol `Key Vault Secrets User` permite leer el secreto desde Container Apps.
- Los nombres se muestran con `az containerapp secret list`; los valores no se exponen.

## Produccion

La siguiente mejora elimina la cadena SAS de Service Bus:

- Asignar roles `Azure Service Bus Data Sender` y `Azure Service Bus Data Receiver` a la identidad.
- Configurar el custom scale rule de KEDA con `identity_id`.
- Mantener Key Vault para otros secretos que no puedan reemplazarse por RBAC.

## Resultado

La aplicacion y KEDA reciben el secreto de forma separada del codigo y sin revelar su valor en la salida.
