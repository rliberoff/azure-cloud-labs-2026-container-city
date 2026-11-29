# RADAR — live HUD in the terminal: replicas of an app (+ queue / wanted level)
#   pwsh tools/radar.ps1 -App crew -ShowQueue
#   pwsh tools/radar.ps1 -App hud
param(
    [string]$App = 'crew',
    [switch]$ShowQueue,
    [int]$Interval = 4
)
$ErrorActionPreference = 'Stop'
$infra = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')) 'infra'
$o = terraform "-chdir=$infra" output -json | ConvertFrom-Json
$RG = $o.resource_group.value; $SB = $o.servicebus_namespace.value; $QUEUE = $o.queue.value

function Stars([int]$active) {
    $n = if ($active -ge 400) { 5 } elseif ($active -ge 150) { 4 } elseif ($active -ge 50) { 3 } elseif ($active -ge 10) { 2 } elseif ($active -ge 1) { 1 } else { 0 }
    ('★' * $n) + ('☆' * (5 - $n))
}

function Convert-AzJson([string[]]$Output) {
    $text = ($Output | Out-String).Trim()
    $arrayStart = $text.IndexOf('[')
    $objectStart = $text.IndexOf('{')

    if ($arrayStart -ge 0 -and ($objectStart -lt 0 -or $arrayStart -lt $objectStart)) {
        $text = $text.Substring($arrayStart)
    }
    elseif ($objectStart -ge 0) {
        $text = $text.Substring($objectStart)
    }

    if (-not $text) { return $null }
    return ($text | ConvertFrom-Json)
}

$prev = -1; $events = New-Object System.Collections.Generic.List[string]
while ($true) {
    $replicaOutput = az containerapp replica list -n $App -g $RG --output json --only-show-errors 2>$null
    $replicaData = Convert-AzJson $replicaOutput
    $replicas = if ($null -eq $replicaData) { 0 } else { @($replicaData).Count }

    $active = 0
    if ($ShowQueue) {
        $queueOutput = az servicebus queue show -g $RG --namespace-name $SB -n $QUEUE --output json --only-show-errors 2>$null
        $queueData = Convert-AzJson $queueOutput
        $active = if ($null -eq $queueData.countDetails.activeMessageCount) { 0 } else { [int]$queueData.countDetails.activeMessageCount }
    }
    $t = Get-Date -Format 'HH:mm:ss'
    if ($prev -ge 0 -and $replicas -gt $prev) { $events.Insert(0, "$t  KEDA: Things are getting busy… +$($replicas - $prev) $App") }
    if ($prev -gt 0 -and $replicas -eq 0)     { $events.Insert(0, "$t  YOU LOST THE TRAFFIC — $App scaled to zero") }
    if ($prev -ge 0 -and $replicas -lt $prev -and $replicas -gt 0) { $events.Insert(0, "$t  -$($prev - $replicas) $App disappear from the cops") }
    $prev = $replicas

    Clear-Host
    Write-Host ' CONTAINER CITY · RADAR ' -ForegroundColor Black -BackgroundColor Magenta
    Write-Host ''
    $hud = "LEVEL {0:00} · REPLICAS {1} · APP {2}" -f ([Math]::Min(5, $replicas) + 1), $replicas, $App
    if ($ShowQueue) { $hud += " · QUEUE $active · WANTED " }
    Write-Host $hud -NoNewline -ForegroundColor Cyan
    if ($ShowQueue) { Write-Host (Stars $active) -ForegroundColor Yellow } else { Write-Host '' }
    Write-Host ''
    Write-Host ('  ' + ('▮ ' * $replicas)) -ForegroundColor Green
    if ($replicas -eq 0) { Write-Host '  (nadie trabajando · 0 € de cómputo)' -ForegroundColor DarkGray }
    Write-Host ''
    $events | Select-Object -First 8 | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
    Write-Host "`n  $t · refresco cada $Interval s · Ctrl+C para salir" -ForegroundColor DarkGray
    Start-Sleep -Seconds $Interval
}
