# NEW VEHICLE UNLOCKED · Revisions + traffic splitting (deploy without getting busted)
. "$PSScriptRoot/_city.ps1"
Mission 'NEW VEHICLE UNLOCKED' 'Nueva revisión con 0% de tráfico -> probar -> 90/10 -> 100%'

Exec { az containerapp revision list -n hud -g $RG --query "[].{revision:name, active:properties.active, traffic:properties.trafficWeight, created:properties.createdTime}" -o table }

# 1) Pin ALL traffic to the current revision (so the new one starts at 0%)
Exec { az containerapp ingress traffic set -n hud -g $RG --revision-weight hud--v1=100 -o table }

# 2) New vehicle: changing env vars = revision-scope change = new revision
Pause-Stage 'ENTER para desbloquear el nuevo vehículo (revisión v2)'
Exec { az containerapp update -n hud -g $RG --revision-suffix v2 --set-env-vars "VEHICLE=Infernus rosa" "THEME=sunset" -o none }
Exec { az containerapp revision label add -n hud -g $RG --label green --revision hud--v2 --no-prompt -o table }

$green = "https://hud---green.$DOMAIN"
Write-Host "Test drive privado (0% del tráfico público): $green" -ForegroundColor Yellow
Exec { Invoke-RestMethod "$green/api/whoami" | Format-List }

# 3) Canary 90/10
Pause-Stage 'ENTER para repartir el tráfico 90% v1 / 10% v2'
Exec { az containerapp ingress traffic set -n hud -g $RG --revision-weight hud--v1=90 hud--v2=10 -o table }
Exec { dotnet run (Join-Path $Tools 'traffic-jam.cs') -- census --url $HUD --requests 200 }

# 4) All in
Pause-Stage 'ENTER para pasar el 100% a v2'
Exec { az containerapp ingress traffic set -n hud -g $RG --revision-weight hud--v2=100 -o table }
Exec { dotnet run (Join-Path $Tools 'traffic-jam.cs') -- census --url $HUD --requests 100 }
