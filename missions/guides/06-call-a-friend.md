# Mision 6: Call a friend

**Script:** `missions/06-call-a-friend.ps1`

## Objetivo

Demostrar comunicacion privada entre `hud` y `dispatch` dentro del mismo entorno Container Apps.

## Conceptos

- `dispatch` usa ingress interno.
- El FQDN interno contiene `.internal`.
- Dentro del entorno se puede resolver por nombre: `http://dispatch`.
- Internet puede alcanzar `hud`, pero no necesita alcanzar `dispatch` directamente.

## Ejecutar

```powershell
pwsh missions/06-call-a-friend.ps1
```

El script intenta una llamada publica a `dispatch` y despues llama al endpoint del HUD que actua como cliente interno.

## Explicar

1. El intento directo a `.internal` falla desde Internet.
2. `apps/hud/Program.cs` usa `DISPATCH_URL=http://dispatch`.
3. El HUD llama a `/ping` en el nombre interno.
4. `dispatch` responde sin publicar un FQDN publico.

## Comprobacion manual

```powershell
az containerapp show -n dispatch -g <resource-group> --query properties.configuration.ingress -o jsonc
Invoke-RestMethod "<hud-url>/api/call-a-friend" | ConvertTo-Json -Depth 4
```

## Resultado

El trafico publico termina en `hud`; la comunicacion con `dispatch` permanece dentro del entorno.
