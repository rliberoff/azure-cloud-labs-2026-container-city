# MISSION #1 · Get it online — ingress, FQDN, target port
. "$PSScriptRoot/_city.ps1"
Mission 'GET IT ONLINE' 'Ingress externo · FQDN · puerto 8080 · TLS gratis'

Exec { az containerapp list -g $RG --query "[].{app:name, ingress:properties.configuration.ingress.external, fqdn:properties.configuration.ingress.fqdn, port:properties.configuration.ingress.targetPort}" -o table }

Exec { az containerapp show -n hud -g $RG --query "properties.configuration.ingress.{external:external, targetPort:targetPort, transport:transport, fqdn:fqdn}" -o jsonc }

Exec { Invoke-RestMethod "$HUD/api/whoami" | Format-List }

Pause-Stage 'ENTER para abrir el HUD en el navegador'
Start-Process $HUD
