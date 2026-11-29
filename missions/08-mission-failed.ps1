# MISSION FAILED · Logs + troubleshooting (a broken revision that never gets traffic)
. "$PSScriptRoot/_city.ps1"
Mission 'MISSION FAILED' 'Revisión rota con 0% de tráfico · logs de consola y de sistema · KQL'

Exec { az monitor app-insights component show --app $APPINSIGHTS -g $RG --query "{name:name, applicationId:applicationId, workspaceResourceId:workspaceResourceId}" -o table }

# Traffic is pinned to hud--v2 (mission 07), so the busted revision gets 0%
Exec { az containerapp update -n hud -g $RG --revision-suffix busted --set-env-vars "CRASH_ON_START=true" --no-wait -o none }

Write-Host "`nEl público sigue en v2. Esperamos a que la revisión rota intente arrancar..." -ForegroundColor Yellow
Start-Sleep -Seconds 40
Exec { az containerapp revision list -n hud -g $RG --query "[].{revision:name, active:properties.active, traffic:properties.trafficWeight, health:properties.healthState, running:properties.runningState}" -o table }

Pause-Stage 'ENTER para ver los logs de SISTEMA (qué dice la plataforma)'
try { Exec { az containerapp logs show -n hud -g $RG --revision hud--busted --type system --tail 15 --format text } }
catch { Write-Host "  (no system logs yet: $($_.Exception.Message))" -ForegroundColor DarkGray }

Pause-Stage 'ENTER para ver los logs en Log Analytics (KQL)'
$kql = "ContainerAppConsoleLogs_CL | where RevisionName_s == 'hud--busted' | project TimeGenerated, Log_s | order by TimeGenerated desc | take 10"
Exec { az monitor log-analytics query -w $LAW --analytics-query $kql -o table }
Write-Host '(Log Analytics tarda 1-3 min en ingerir: si sale vacío, el portal -> Log stream es inmediato)' -ForegroundColor DarkGray

Pause-Stage 'ENTER para retirar la revisión rota'
Exec { az containerapp revision deactivate -n hud -g $RG --revision hud--busted -o none }
Exec { az containerapp revision list -n hud -g $RG --query "[].{revision:name, active:properties.active, traffic:properties.trafficWeight}" -o table }

Write-Host "`nBonus (Ignite 2026, preview): portal -> container app -> 'Debug with Azure SRE Agent'" -ForegroundColor Magenta
