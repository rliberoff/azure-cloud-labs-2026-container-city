# NEED BACKUP · Réplicas + escalado HTTP (concurrent requests)
# Tip: en otra terminal ->  pwsh tools/radar.ps1 -App hud
param([int]$Seconds = 90, [int]$Concurrency = 120)
. "$PSScriptRoot/_city.ps1"
Mission 'NEED BACKUP' 'Regla HTTP: 1 réplica por cada 10 peticiones concurrentes (máx. 10)'

Exec { az containerapp show -n hud -g $RG --query "properties.template.scale" -o jsonc }
Exec { az containerapp replica list -n hud -g $RG --query "[].{replica:name, created:properties.createdTime, state:properties.runningState}" -o table }

Pause-Stage "ENTER para provocar un atasco de tráfico ($Concurrency conexiones, $Seconds s)"
Exec { dotnet run (Join-Path $Tools 'traffic-jam.cs') -- jam --url $HUD --seconds $Seconds --concurrency $Concurrency }

Exec { az containerapp replica list -n hud -g $RG --query "[].{replica:name, created:properties.createdTime}" -o table }
