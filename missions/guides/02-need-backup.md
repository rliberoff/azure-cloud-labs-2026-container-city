# Mision 2: Need backup

**Script:** `missions/02-need-backup.ps1`

## Objetivo

Demostrar escalado HTTP: una replica por cada diez peticiones concurrentes, hasta diez replicas.

## Conceptos

- Una replica es una instancia independiente del contenedor.
- `concurrentRequests: 10` es el umbral configurado.
- `minReplicas` y `maxReplicas` establecen limites.
- Container Apps observa la carga y escala sin administrar Kubernetes.

## Preparar

En una segunda terminal:

```powershell
pwsh tools/radar.ps1 -App hud
```

## Ejecutar

```powershell
pwsh missions/02-need-backup.ps1
```

Carga personalizada:

```powershell
pwsh missions/02-need-backup.ps1 -Seconds 120 -Concurrency 180
```

## Explicar

1. El script consulta la politica de escala y las replicas iniciales.
2. `traffic-jam` manda solicitudes concurrentes a `/api/traffic`.
3. Varias replicas empiezan a atender.
4. Al bajar la carga, el escalado se contrae durante el enfriamiento.

## Comandos manuales

```powershell
az containerapp show -n hud -g <resource-group> --query properties.template.scale -o jsonc
az containerapp replica list -n hud -g <resource-group> -o table
```

## Resultado

La app aumenta replicas bajo carga y muestra una escalabilidad horizontal basada en una senal HTTP declarativa.
