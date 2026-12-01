# 🎮 Container City: The Cloud Job

Demos para la sesión introductoria de **Azure Container Apps** en **Azure Cloud Labs 2026**.
Por Celeste Sánchez Fresneda y Rodrigo Liberoff.

> Llegas a Container City con un único contenedor y una misión: ponerlo en producción.
> Al terminar el tutorial tienes ingress, autoescalado, revisiones, secretos, observabilidad
> y comunicación interna, **sin haber administrado Kubernetes**.

📑 **Slides de la sesión:** [Ven a ACA, novato (PDF)](docs/azure-cloud-lab-2026--ven_aca_novato%20-%20v1.0.pptx.pdf)

## 🕶️ Conoce al crew

<!-- markdownlint-disable MD033 -->
<p align="center">
  <img src="docs/crew/portada-reparto.png" alt="El reparto de Container City al atardecer en Vice City" width="720">
</p>

Cada concepto de Azure Container Apps tiene su personaje. Ellos te acompañan durante las misiones: si sabes quién es quién, sabes qué hace la plataforma por ti.

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/crew/01%20-%20Mr.%20K/01-mr-k-1-retrato.png" alt="Mr. K" width="110"><br>
      <b>Mr. K</b><br>
      <sub>Kubernetes (por debajo)</sub><br>
      <sub><i>«Yo muevo la ciudad. Tú no me ves.»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/02%20-%20Envoy/02-envoy-1-retrato.png" alt="Envoy" width="110"><br>
      <b>Envoy</b><br>
      <sub><a href="missions/guides/01-get-it-online.md">Ingress y TLS</a></sub><br>
      <sub><i>«Sin HTTPS no entras.»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/03%20-%20KEDA/03-keda-1-retrato.png" alt="KEDA" width="110"><br>
      <b>KEDA</b><br>
      <sub><a href="missions/guides/03-wanted-keda.md">Escalado por eventos</a></sub><br>
      <sub><i>«Things are getting busy…»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/04%20-%20Vault/04-vault-1-retrato.png" alt="Vault" width="110"><br>
      <b>Vault</b><br>
      <sub><a href="missions/guides/05-inventory-secrets.md">Secretos y Key Vault</a></sub><br>
      <sub><i>«Lo que guardo, no lo ve nadie.»</i></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="docs/crew/05%20-%20Dispatch/05-dispatch-1-retrato.png" alt="Dispatch" width="110"><br>
      <b>Dispatch</b><br>
      <sub><a href="missions/guides/06-call-a-friend.md">Comunicación interna</a></sub><br>
      <sub><i>«10-4. Sin salir del barrio.»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/06%20-%20Rev/06-rev-1-retrato.png" alt="Rev" width="110"><br>
      <b>Rev</b><br>
      <sub><a href="missions/guides/07-new-vehicle-revisions.md">Revisiones y tráfico</a></sub><br>
      <sub><i>«Cada cambio, un coche nuevo.»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/07%20-%20Detective%20Log/07-detective-log-1-retrato.png" alt="Detective Log" width="110"><br>
      <b>Detective Log</b><br>
      <sub><a href="missions/guides/08-mission-failed.md">Logs y observabilidad</a></sub><br>
      <sub><i>«Todo queda escrito.»</i></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/crew/08%20-%20Cash/08-cash-1-retrato.png" alt="Cash" width="110"><br>
      <b>Cash</b><br>
      <sub><a href="#coste">Pago por uso</a></sub><br>
      <sub><i>«Aquí se paga por segundo.»</i></sub>
    </td>
  </tr>
</table>
<!-- markdownlint-enable MD033 -->

👉 Fichas completas, escenas de cada personaje y su misión en [`docs/crew/`](docs/crew/) y en el [reparto en PDF](docs/crew/Reparto%20de%20Personajes%20-%20Edici%C3%B3n%20GTA.pdf).

> No confundas al crew (el reparto) con `crew`, la app worker que procesa la cola de golpes.

## La ciudad

```text
                  Internet
                     |
                     │ HTTPS (TLS gratis)
                     |
             ┌───────▼────────┐    http://dispatch      ┌──────────────┐
             │  hud           │ ───────────────────────►│  dispatch    │
             │  ingress EXT   │   (ingress interno)     │  ingress INT │
             │  HTTP scaling  │                         └──────┬───────┘
             │  revisiones    │                                │ envía trabajos
             └────────────────┘                         ┌──────▼───────┐
                                                        │ Service Bus  │
   Container Apps Environment (Consumption)             │ cola heists  │
   Log Analytics · ACR · Managed Identity (AcrPull)     └──────┬───────┘
                                                               │ KEDA  azure-servicebus
                                                        ┌──────▼───────┐
                                                        │  crew        │
                                                        │  sin ingress │
                                                        │  0 → 10 → 0  │
                                                        └──────────────┘
```

Las tres apps están escritas en **C# con .NET 10** (ASP.NET Core minimal APIs y un worker de consola), **sin paquetes NuGet**: hablan con Service Bus por su API REST con una firma SAS (`ServiceBusRest.cs`). Las imágenes se construyen con un Dockerfile multi-stage y salen en una imagen **chiseled** (sin shell, sin gestor de paquetes y sin root).

| App | Qué enseña | Configuración clave |
| --- | --- | --- |
| `hud` | Ingress externo, FQDN, réplicas, escalado HTTP, revisiones, reparto 90/10 | `revision_mode = Multiple`, `http_scale_rule` (10 concurrentes), min 1 / max 10 |
| `dispatch` | Service-to-service, ingress **interno**, secretos | `external_enabled = false`, se llama como `http://dispatch` |
| `crew` | KEDA, scale to zero, secretos en reglas de escalado | `azure-servicebus`, `messageCount = 10`, min 0 / max 10, cooldown 60 s |

## Requisitos

- Suscripción de Azure con permisos de Owner (o Contributor + User Access Administrator, por el `AcrPull`)
- Azure CLI 2.70+ con la extensión `containerapp` (la instala `00-prereqs.ps1`)
- Terraform 1.9+ (provider `azurerm` 5.11+)
- PowerShell 7 (`pwsh`) para las misiones
- .NET 10 SDK: solo para `tools/traffic-jam.cs` (app de un solo archivo: `dotnet run tools/traffic-jam.cs -- census --url <hud>`) y para el ensayo offline
- **No** hace falta Docker: las imágenes se construyen en la nube con ACR Tasks

## Construir la ciudad (≈ 8-10 min, hazlo ANTES de la charla)

```powershell
az login
pwsh missions/00-prereqs.ps1

cd infra
cp terraform.tfvars.example terraform.tfvars   # pon tu subscription_id
terraform init
terraform apply
terraform output hud_url
```

Terraform crea el resource group, Log Analytics, ACR, la identidad gestionada con `AcrPull`, Service Bus, el entorno y las 3 apps. Además construye las imágenes con `az acr build` mediante `terraform_data`.

### Plan B: ACR Tasks no disponible

Algunas suscripciones (p. ej. de prueba) o regiones no permiten `az acr build`:

```powershell
cd infra
terraform apply -var build_images=false -target azurerm_container_registry.city
pwsh ../missions/00-build-local.ps1          # docker build + push
terraform apply -var build_images=false
```

## Las misiones (guion de las demos)

| Slide / momento del juego | Script | Duración |
| --- | --- | --- |
| Mission #1 · Get it online | `01-get-it-online.ps1` | 2 min |
| Need backup · Réplicas | `02-need-backup.ps1` + `tools/radar.ps1 -App hud` | 3 min |
| Wanted ★★★★★ · KEDA | `03-wanted-keda.ps1` + `tools/radar.ps1 -App crew -ShowQueue` | 4 min |
| Disappear from the cops · Scale to zero | `04-disappear.ps1` | 2 min |
| Weapons / Inventory · Secrets | `05-inventory-secrets.ps1` | 2 min |
| Call a friend · Internal ingress | `06-call-a-friend.ps1` | 2 min |
| New vehicle unlocked · Revisions | `07-new-vehicle-revisions.ps1` | 4 min |
| Mission failed · Logs | `08-mission-failed.ps1` | 3 min |
| Game over | `99-cleanup.ps1` | — |

**Montaje recomendado en el escenario:** navegador con el HUD a la izquierda, `radar.ps1` a la derecha y la terminal de misiones abajo. El HUD del navegador sube las estrellas con la cola, muestra al NPC **KEDA** ("Things are getting busy…") y el banner **YOU LOST THE COPS** cuando la cola se vacía.

Para explicar qué hace cada aplicación, qué ejecuta cada botón y qué observar en la demo:

- [Guión de presentación](docs/demo-script.md)
- [Guía técnica detallada de las aplicaciones](docs/demo-applications.md)

> ⚠️ Las misiones 07 y 08 modifican `hud` con la CLI. Terraform ignora esos cambios (`lifecycle.ignore_changes`) para no "pelearse" con los jugadores. Para volver al estado inicial entre ensayos: `terraform apply -replace azurerm_container_app.hud`.

## Ensayo offline (sin Azure)

La infraestructura despliega también un componente Application Insights conectado al mismo Log Analytics workspace usado por el entorno Container Apps. Las tablas de logs de Container Apps se consultan en ese workspace con KQL; Application Insights queda preparado para instrumentación SDK u OpenTelemetry futura.

`dispatch` tiene un **modo simulado** (cola en memoria) si no hay `SERVICEBUS_CONNECTION`:

```powershell
# terminal 1
cd apps/dispatch; $env:ASPNETCORE_URLS='http://localhost:8081'; dotnet run
# terminal 2
cd apps/hud; $env:ASPNETCORE_URLS='http://localhost:8080'; $env:DISPATCH_URL='http://localhost:8081'; dotnet run
# http://localhost:8080  -> el HUD funciona, las estrellas suben y bajan
```

Útil también como plan C si la wifi del evento falla.

## Coste

Plan Consumption: 180.000 vCPU-s, 360.000 GiB-s y 2 M de peticiones gratis al mes por suscripción. Con `min_replicas = 1` en `hud` y `dispatch` (0,25 vCPU), un día de ensayos cuesta céntimos; la `crew` en reposo cuesta 0. **Ejecuta `99-cleanup.ps1` al terminar.**

## Estructura de las apps

```text
apps/
  hud/        Hud.csproj · Program.cs · wwwroot/index.html · Dockerfile
  dispatch/   Dispatch.csproj · Program.cs · ServiceBusRest.cs · Dockerfile
  crew/       Crew.csproj · Program.cs · ServiceBusRest.cs · Dockerfile
tools/
  traffic-jam.cs   (app de un solo archivo de .NET 10)
  radar.ps1
```

`ServiceBusRest.cs` está repetido en `dispatch` y `crew` a propósito: cada carpeta es el contexto de build de `az acr build` y tiene que ser autosuficiente. La cadena SAS de Service Bus se almacena en Key Vault y `dispatch`/`crew` la reciben mediante una referencia de secreto y una identidad gestionada asignada por usuario. En una evolución a producción puedes reemplazar esta cadena por RBAC de Service Bus mediante identidad gestionada.

## Qué está validado y qué no

- ✅ Las tres apps compilan con .NET 10 sin warnings (`TreatWarningsAsErrors`) y se han probado en local: HUD + Dispatch en modo simulado, error 502 si Dispatch no responde, `CRASH_ON_START`, y Crew sin secreto
- ✅ `ServiceBusRest` probado contra un Service Bus simulado que valida la firma SAS: envío por lotes, contador de la cola, recepción peek-lock y completado
- ✅ `tools/traffic-jam.cs` probado (`jam` y `census`)
- ⚠️ No se ha construido ninguna imagen Docker (no había Docker ni acceso a `mcr.microsoft.com` en el entorno donde se escribió)
- ✅ Sintaxis HCL comprobada con un parser
- ⚠️ No se ha ejecutado `terraform validate`/`apply` contra Azure ni los `.ps1` en PowerShell: **haz un `terraform apply` completo y un ensayo de todas las misiones antes del evento**

## Guías de las misiones

Guías para ejecutar, observar y explicar cada parte del escenario:

| Misión | Guía |
| --- | --- |
| Mission #1 · Get it online | [Ejecutar y explicar](missions/guides/01-get-it-online.md) |
| Mission #2 · Need backup | [Ejecutar y explicar](missions/guides/02-need-backup.md) |
| Mission #3 · Wanted ★★★★★ · KEDA | [Ejecutar y explicar](missions/guides/03-wanted-keda.md) |
| Mission #4 · Disappear from the cops | [Ejecutar y explicar](missions/guides/04-disappear.md) |
| Mission #5 · Weapons / Inventory · Secrets | [Ejecutar y explicar](missions/guides/05-inventory-secrets.md) |
| Mission #6 · Call a friend | [Ejecutar y explicar](missions/guides/06-call-a-friend.md) |
| Mission #7 · New vehicle unlocked · Revisions | [Ejecutar y explicar](missions/guides/07-new-vehicle-revisions.md) |
| Mission #8 · Mission failed · Logs | [Ejecutar y explicar](missions/guides/08-mission-failed.md) |
| Game over · Cleanup | [Ejecutar y explicar](missions/guides/99-game-over.md) |
