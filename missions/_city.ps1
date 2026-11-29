# Shared helpers for the missions. Dot-source it:  . "$PSScriptRoot/_city.ps1"
$ErrorActionPreference = 'Stop'

$Global:Root  = Resolve-Path (Join-Path $PSScriptRoot '..')
$Global:Infra = Join-Path $Global:Root 'infra'
$Global:Tools = Join-Path $Global:Root 'tools'

$o = terraform "-chdir=$Global:Infra" output -json | ConvertFrom-Json
$Global:RG     = $o.resource_group.value
$Global:HUD    = $o.hud_url.value
$Global:SB     = $o.servicebus_namespace.value
$Global:QUEUE  = $o.queue.value
$Global:ACR    = $o.acr_name.value
$Global:KV     = $o.key_vault_name.value
$Global:APPINSIGHTS = $o.application_insights_name.value
$Global:LAW    = $o.log_analytics_workspace_id.value
$Global:DOMAIN = $o.environment_domain.value

function Mission([string]$Title, [string]$Subtitle = '') {
    Write-Host ''
    Write-Host ('█' * 64) -ForegroundColor Magenta
    Write-Host ("  MISSION: $Title") -ForegroundColor Yellow
    if ($Subtitle) { Write-Host "  $Subtitle" -ForegroundColor DarkGray }
    Write-Host ('█' * 64) -ForegroundColor Magenta
}

# Prints the command (as written, with variable names) and runs it.
function Exec([scriptblock]$Block) {
    Write-Host ("`n> " + $Block.ToString().Trim()) -ForegroundColor Cyan
    & $Block
}

function Pause-Stage([string]$Text = 'Pulsa ENTER para continuar') {
    Write-Host "`n[$Text]" -ForegroundColor DarkYellow -NoNewline
    [void](Read-Host)
}

Write-Host "Container City → RG=$RG · HUD=$HUD" -ForegroundColor DarkGray
