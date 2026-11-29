# CALL A FRIEND · Service-to-service with internal ingress
. "$PSScriptRoot/_city.ps1"
Mission 'CALL A FRIEND' 'dispatch tiene ingress INTERNO: sólo se le llama desde dentro del entorno'

$fqdn = az containerapp show -n dispatch -g $RG --query properties.configuration.ingress.fqdn -o tsv
Write-Host "dispatch FQDN: $fqdn   <- fíjate en el segmento .internal." -ForegroundColor Yellow

Write-Host "`nIntento 1: llamar a dispatch desde Internet..." -ForegroundColor Yellow
try {
    Exec { Invoke-RestMethod "https://$fqdn/ping" -TimeoutSec 10 }
} catch {
    Write-Host "  ✖ BUSTED: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "`nIntento 2: que el HUD llame a su amigo por nombre (http://dispatch)..." -ForegroundColor Yellow
Exec { Invoke-RestMethod "$HUD/api/call-a-friend" | ConvertTo-Json -Depth 4 }
