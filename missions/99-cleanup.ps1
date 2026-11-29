# GAME OVER · Destroy Container City (avoid surprises on the bill)
$ErrorActionPreference = 'Stop'
$infra = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')) 'infra'
terraform "-chdir=$infra" destroy
