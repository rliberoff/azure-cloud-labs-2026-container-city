# Mision 8: Mission failed

**Script:** `missions/08-mission-failed.ps1`

## Objetivo

Crear una revision que falle al arrancar y diagnosticarla sin quitar el trafico publico de la revision estable.

## Conceptos

- `CRASH_ON_START=true` hace terminar el proceso al iniciar.
- Una revision puede fallar con 0% de trafico.
- Los logs de sistema describen la plataforma; los logs de consola describen el proceso.
- Log Analytics puede tardar varios minutos en ingerir datos.

## Ejecutar

Ejecutar despues de la mission 07:

```powershell
pwsh missions/08-mission-failed.ps1
```

El script espera cuarenta segundos, consulta estados, muestra el Application Insights conectado al workspace, muestra logs de sistema y ejecuta una consulta KQL.

## Explicar

1. `hud--busted` recibe una revision nueva y termina al arrancar.
2. El publico permanece en `hud--v2`.
3. La revision rota muestra estado y logs de fallo.
4. KQL filtra por `RevisionName_s == 'hud--busted'`.
5. Al terminar, la revision rota se desactiva.

## Logs manuales

```powershell
az containerapp revision list -n hud -g <resource-group> --query "[].{revision:name,health:properties.healthState,running:properties.runningState,traffic:properties.trafficWeight}" -o table
az containerapp logs show -n hud -g <resource-group> --revision hud--busted --type system --tail 15 --format text
az containerapp logs show -n hud -g <resource-group> --revision hud--busted --type console --tail 15 --format text
```

## KQL

```kusto
ContainerAppConsoleLogs_CL
| where RevisionName_s == "hud--busted"
| project TimeGenerated, Log_s
| order by TimeGenerated desc
| take 10
```

Si no hay datos, usa Log stream en el portal o espera uno a tres minutos.

## Resultado

Un despliegue fallido queda aislado y la revision estable sigue atendiendo usuarios mientras se diagnostica el problema.
