# PLAN B: if ACR Tasks (az acr build) is not available in your subscription/region.
# 1) terraform apply -var build_images=false -target azurerm_container_registry.city
# 2) run this script (needs Docker Desktop)
# 3) terraform apply -var build_images=false
param([string]$Tag = '1.0.0')
$ErrorActionPreference = 'Stop'
$root  = Resolve-Path (Join-Path $PSScriptRoot '..')
$acr   = terraform "-chdir=$(Join-Path $root 'infra')" output -raw acr_name
$login = terraform "-chdir=$(Join-Path $root 'infra')" output -raw acr_login_server

az acr login --name $acr
foreach ($app in 'hud', 'dispatch', 'crew') {
    $img = "$login/${app}:$Tag"
    Write-Host "Building $img" -ForegroundColor Yellow
    docker build --platform linux/amd64 -t $img (Join-Path $root "apps/$app")
    docker push $img
}
