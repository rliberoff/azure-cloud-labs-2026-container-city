# Game over: Cleanup

**Script:** `missions/99-cleanup.ps1`

## Objetivo

Eliminar toda la infraestructura creada por Terraform y evitar costes despues del ensayo o evento.

## Ejecutar

```powershell
pwsh missions/99-cleanup.ps1
```

El script ejecuta:

```powershell
terraform -chdir=infra destroy
```

## Explicar

- Terraform conoce los recursos creados por el estado.
- `destroy` elimina el resource group y sus dependencias administradas.
- Esta operacion debe ejecutarse solo al terminar el laboratorio.

## Verificar

```powershell
terraform -chdir=infra state list
az resource list --resource-group <resource-group> --query "[].{name:name,type:type}" -o table
```

Si Terraform no puede destruir todo, elimina el resource group como ultima opcion:

```powershell
az group delete --name <resource-group> --yes --no-wait
```

## Resultado

Container City queda eliminado y deja de consumir recursos administrados por el laboratorio.
