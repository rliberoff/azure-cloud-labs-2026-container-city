# WANTED ★★★★★ · KEDA azure-servicebus scaler
# Tip: abre el radar ANTES en otra terminal ->  pwsh tools/radar.ps1 -App crew -ShowQueue
param([int]$Jobs = 300)
. "$PSScriptRoot/_city.ps1"
Mission 'WANTED ★★★★★' 'KEDA: 1 miembro de la crew por cada 10 trabajos en la cola'

Exec { az containerapp show -n crew -g $RG --query "properties.template.scale" -o jsonc }
Exec { az containerapp replica list -n crew -g $RG -o table }   # 0 réplicas: nadie trabaja, nadie paga

Pause-Stage "ENTER para empezar el golpe ($Jobs trabajos)"
Exec { Invoke-RestMethod -Method Post "$HUD/api/heist?count=$Jobs" | Format-List }

Write-Host "`nKEDA consulta la cola cada 10 s. Mira el radar y el HUD: sube el nivel de búsqueda..." -ForegroundColor Yellow
Pause-Stage 'ENTER para ver los logs de la crew'
Exec { az containerapp logs show -n crew -g $RG --type console --tail 20 --format text }
