# Mision 3: Wanted KEDA

**Script:** `missions/03-wanted-keda.ps1`

## Objetivo

Demostrar KEDA con Azure Service Bus: crear replicas de `crew` segun los mensajes activos en la cola.

## Conceptos

- KEDA observa una fuente externa y calcula replicas.
- `messageCount: 10` indica una replica aproximadamente por diez mensajes.
- `crew` no tiene ingress publico.
- `minReplicas: 0` permite apagar el worker; `maxReplicas: 10` limita el crecimiento.

## Preparar

En otra terminal:

```powershell
pwsh tools/radar.ps1 -App crew -ShowQueue
```

## Ejecutar

```powershell
pwsh missions/03-wanted-keda.ps1
```

Carga personalizada:

```powershell
pwsh missions/03-wanted-keda.ps1 -Jobs 500
```

## Explicar

1. Empieza con cero replicas y cola vacia.
2. `/api/heist` envia trabajos a `dispatch` y luego a Service Bus.
3. KEDA consulta la cola aproximadamente cada diez segundos.
4. Aparecen replicas de `crew` y el radar/HUD muestran el nivel buscado.
5. Los logs muestran que los workers reciben y completan mensajes.

## Comandos manuales

```powershell
az containerapp show -n crew -g <resource-group> --query properties.template.scale -o jsonc
az containerapp replica list -n crew -g <resource-group> -o table
az containerapp logs show -n crew -g <resource-group> --type console --tail 20 --format text
```

## Resultado

La cola dispara el escalado y el aumento de replicas permite consumir trabajos de forma concurrente.
