# DISAPPEAR FROM THE COPS · Scale to zero
. "$PSScriptRoot/_city.ps1"
Mission 'DISAPPEAR FROM THE COPS' 'Cola vacía + cooldown 60 s => 0 réplicas => 0 € de cómputo'

Exec { az servicebus queue show -g $RG --namespace-name $SB -n $QUEUE --query "{queue:name, active:countDetails.activeMessageCount}" -o table }
Exec { az containerapp show -n crew -g $RG --query "{min:properties.template.scale.minReplicas, max:properties.template.scale.maxReplicas, cooldown:properties.template.scale.cooldownPeriod, polling:properties.template.scale.pollingInterval}" -o table }

Write-Host "`nEsperando a que la crew desaparezca..." -ForegroundColor Yellow
do {
    $replicas = & az containerapp replica list -n crew -g $RG --output json 2>$null | ConvertFrom-Json
    $n = @($replicas).Count
    Write-Host ("  {0:HH:mm:ss}  crew replicas: {1}" -f (Get-Date), $n)
    if ($n -gt 0) { Start-Sleep -Seconds 10 }
} while ($n -gt 0)

Write-Host "`n   >>> YOU LOST THE COPS <<<   " -ForegroundColor Black -BackgroundColor Yellow
