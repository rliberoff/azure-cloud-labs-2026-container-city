# Mision 7: New vehicle unlocked

**Script:** `missions/07-new-vehicle-revisions.ps1`

## Objetivo

Crear una revision nueva, probarla con cero por ciento de trafico y promocionar su lanzamiento gradualmente.

## Conceptos

- Una revision es una configuracion inmutable del app.
- Cambiar una variable de entorno puede crear una nueva revision.
- Un label permite probar una revision por URL privada.
- Los pesos de trafico permiten canary deployments y rollbacks.

## Ejecutar

```powershell
pwsh missions/07-new-vehicle-revisions.ps1
```

El script realiza:

1. Fija el 100% en `hud--v1`.
2. Crea `hud--v2` con `VEHICLE=Infernus rosa` y `THEME=sunset`.
3. Agrega el label `green`.
4. Prueba la revision con 0% de trafico publico.
5. Reparte 90%/10%.
6. Mueve el 100% a `v2`.

## Explicar

- `revision list` muestra revision, peso y estado.
- El label permite una prueba privada antes de recibir trafico.
- 90/10 permite observar una fraccion de usuarios en la nueva revision.
- El cambio a 100/0 completa la promocion.

## Comandos manuales

```powershell
az containerapp revision list -n hud -g <resource-group> --query "[].{revision:name,active:properties.active,traffic:properties.trafficWeight}" -o table
az containerapp ingress traffic set -n hud -g <resource-group> --revision-weight hud--v1=90 hud--v2=10 -o table
az containerapp ingress traffic set -n hud -g <resource-group> --revision-weight hud--v2=100 -o table
```

## Restaurar

```powershell
cd infra
terraform apply -replace azurerm_container_app.hud
```

## Resultado

Una revision nueva puede probarse antes de recibir trafico y luego promocionarse gradualmente.
