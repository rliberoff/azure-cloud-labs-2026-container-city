# Run ONCE before terraform apply (or the day before the talk).
$ErrorActionPreference = 'Stop'

Write-Host 'Checking tools...' -ForegroundColor Yellow
foreach ($t in 'az', 'terraform', 'dotnet') {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { throw "Missing tool: $t" }
}
$sdk = (dotnet --version)
if ([version]($sdk -replace '-.*$') -lt [version]'10.0') { throw ".NET 10 SDK required for tools/traffic-jam.cs (found $sdk)" }
az account show --query '{subscription:name, id:id, user:user.name}' -o table

Write-Host 'Installing / upgrading the containerapp CLI extension...' -ForegroundColor Yellow
az extension add --name containerapp --upgrade --only-show-errors

Write-Host 'Registering resource providers...' -ForegroundColor Yellow
foreach ($rp in 'Microsoft.App', 'Microsoft.ContainerRegistry', 'Microsoft.ServiceBus',
                'Microsoft.OperationalInsights', 'Microsoft.ManagedIdentity', 'Microsoft.KeyVault') {
    az provider register --namespace $rp --wait --only-show-errors
    Write-Host "  ✔ $rp"
}

Write-Host "`nReady. Next:" -ForegroundColor Green
Write-Host '  cd infra; cp terraform.tfvars.example terraform.tfvars  (edit subscription_id)'
Write-Host '  terraform init; terraform apply'
