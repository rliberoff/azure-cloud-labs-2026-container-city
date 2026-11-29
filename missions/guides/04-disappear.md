# Mision 4: Disappear from the cops

**Script:** `missions/04-disappear.ps1`

## Objetivo

Demostrar scale to zero despues de vaciar la cola y completar el periodo de enfriamiento.

## Conceptos

- Una cola vacia permite reducir replicas.
- El `cooldownPeriod` evita reaccionar demasiado pronto.
- `minReplicas: 0` permite llegar a cero.
- Cero replicas significa cero computacion activa para `crew`.

## Ejecutar

```powershell
pwsh missions/04-disappear.ps1
```

El script muestra cola y configuracion, despues espera hasta que `crew` tenga cero replicas.

## Explicar

- KEDA sigue una regla de deseado cero mientras no haya mensajes activos.
- El cooldown de sesenta segundos puede retrasar la reduccion.
- Los workers que ya procesaban mensajes pueden tardar en liberar sus replicas.
- Al llegar a cero, el HUD muestra que se perdio el rastro.

## Comandos manuales

```powershell
az servicebus queue show -g <resource-group> --namespace-name <namespace> -n heists --query "{active:countDetails.activeMessageCount}" -o table
az containerapp show -n crew -g <resource-group> --query "{min:properties.template.scale.minReplicas,max:properties.template.scale.maxReplicas,cooldown:properties.template.scale.cooldownPeriod}" -o table
az containerapp replica list -n crew -g <resource-group> -o table
```

## Resultado

`crew` queda con cero replicas y conserva su despliegue, secretos y reglas sin coste de computacion.
