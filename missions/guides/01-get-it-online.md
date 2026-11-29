# Mision 1: Get it online

**Script:** `missions/01-get-it-online.ps1`

## Objetivo

Mostrar como una app externa recibe una URL HTTPS publica, escucha en el puerto `8080` y publica una revision accesible desde Internet.

## Conceptos

- Ingress externo resuelve el trafico publico hacia el contenedor.
- El FQDN es la URL HTTPS administrada por Container Apps.
- TLS termina en la plataforma y el contenedor usa HTTP.
- `/api/whoami` identifica app, revision y replica.

## Ejecutar

```powershell
pwsh missions/01-get-it-online.ps1
```

El script muestra las apps, configura el FQDN de `hud`, consulta `/api/whoami` y abre el navegador.

## Explicar

1. `targetPort: 8080` es el puerto del contenedor.
2. `fqdn` es el endpoint publico.
3. `external: true` permite recibir trafico de Internet.
4. Sin configurar certificados, el endpoint ya usa HTTPS.

## Comprobacion manual

```powershell
az containerapp show -n hud -g <resource-group> --query properties.configuration.ingress -o jsonc
terraform -chdir=infra output hud_url
Invoke-RestMethod "$(terraform -chdir=infra output -raw hud_url)/api/whoami" | Format-List
```

## Resultado

El HUD responde publicamente y permite relacionar FQDN, puerto de contenedor y replica que atiende.
