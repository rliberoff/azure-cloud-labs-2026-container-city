# Guion de la demo: Container City

Documento de presentacion para ejecutar y explicar cada parte de Container City con el navegador y las terminales.

## Preparacion antes de comenzar

1. Situarse en la raíz del repositorio y desplegar la infraestructura:

   ```powershell
   cd f:\repos\personal\azure-cloud-labs-2026-container-city
   az login
   pwsh missions/00-prereqs.ps1
   cd infra
   terraform init
   terraform apply
   cd ..
   ```

2. Obtener la URL del HUD y abrirla en el navegador:

   ```powershell
   terraform -chdir=infra output -raw hud_url
   ```

   Copia la salida y abre la URL con HTTPS en el navegador.

3. Abrir una terminal para el radar de `hud`:

   ```powershell
   cd f:\repos\personal\azure-cloud-labs-2026-container-city
   pwsh tools/radar.ps1 -App hud
   ```

4. Abrir una segunda terminal para los scripts de misiones:

   ```powershell
   cd f:\repos\personal\azure-cloud-labs-2026-container-city
   pwsh
   ```

   Desde esta terminal ejecuta los scripts `pwsh missions/<mission>.ps1`.

5. Abrir una tercera terminal para el radar de `crew` durante la misión KEDA:

   ```powershell
   cd f:\repos\personal\azure-cloud-labs-2026-container-city
   pwsh tools/radar.ps1 -App crew -ShowQueue
   ```

6. Abrir Log stream o el portal de Azure para la observabilidad:

   ```powershell
   az containerapp logs show -n hud -g <resource-group> --type console --tail 20 --format text
   ```

   Usa Log stream en el portal durante la misión de logs si la terminal no muestra datos todavía.

Distribucion recomendada:

- Navegador: izquierda.
- Radar: derecha.
- Scripts y CLI: parte inferior.
- HUD de VS Code: solamente si necesitas navegar el codigo.

### Cuando usar el navegador, los scripts y la observacion

- **Navegador / HUD:** genera acciones de usuario con los botones y muestra el estado visual. Sirve para observar el recorrido desde el lado del usuario.
- **Script de misión:** ejecuta o modifica Azure, genera carga y automatiza comprobaciones. Utiliza `pwsh missions/<misión>.ps1` cuando la acción técnica debe mostrarse paso a paso.
- **Radar / Azure CLI:** observa replicas, mensajes activos, trafico, secretos y revisiones sin cambiar la experiencia del usuario.
- **Portal / Log stream:** amplía la observabilidad cuando el navegador o la terminal no muestran suficientes detalles de logs y estados.

Regla practica: usa el navegador para iniciar acciones que tenga el usuario final; usa el script para preparar, desplegar o diagnosticar Azure; usa el radar y la CLI para observar el efecto.

Estado inicial recomendado:

- Cola vacia.
- Una replica de `hud` activa.
- Una replica de `dispatch` activa.
- Cero replicas de `crew`.
- El HUD muestra el vehiculo `Sedan gris de alquiler`.
- No hay revisiones adicionales ni revision de fallo pendientes.

Vuelve al estado inicial entre ensayos:

```powershell
cd infra
terraform apply -replace azurerm_container_app.hud
```

---

## Acto 1: Presentar Container City

**Duracion:** 2 minutos

**Accion:** mostrar el diagrama de la ciudad, el navegador y el HUD sin pulsar todavia los botones.

**Decir:**

> Container City representa una aplicacion de produccion construida sobre Azure Container Apps sin administrar Kubernetes. `hud` recibe trafico publico, `dispatch` recibe llamadas internas y `crew` procesa trabajos de una cola. La placa roja solo es una frontera: la aplicacion real y la infraestructura son parte del mismo entorno.

**Explicar mientras señalas el HUD:**

- `LEVEL` muestra el nivel visual de busqueda.
- `REV` identifica la revision que atendio la pagina.
- `REPLICA` identifica la replica que respondio.
- `REPLICAS` pueden cambiar sin que el usuario tenga que conocerlas.
- Las estrellas provienen de la cantidad de mensajes activos en Service Bus.

**Ejecutar:**

```powershell
pwsh missions/01-get-it-online.ps1
```

**Decir:**

> Container Apps administra la URL publica y termina TLS. El contenedor no necesita configurar certificados ni un balanceador por si solo.

**Observar:**

- FQDN publico de `hud`.
- Puerto de ingress `8080`.
- Revision y replica en `/api/whoami`.
- El vehiculo y el tema inicial.

**Punto clave:** la infraestructura expone una aplicacion, no solamente un contenedor.

---

## Acto 2: Escalar HUD con HTTP

**Duracion:** 3 minutos

**Accion:** abrir el radar y generar carga HTTP.

**Accion del script:** el script genera carga contra `/api/traffic`; no uses ni pulses botones del navegador en este acto.

**Terminal 1:**

```powershell
pwsh tools/radar.ps1 -App hud
```

**Terminal 2:**

```powershell
pwsh missions/02-need-backup.ps1
```

**Decir antes de aceptar la carga:**

> Ahora no vamos a variar CPU manualmente. La regla de escala observa solicitudes concurrentes. Esta configuracion usa una replica por cada diez peticiones simultaneas, hasta diez replicas.

**Pulsar:** no pulsa ningun boton del navegador. El script genera carga contra `/api/traffic`.

**Observar:**

- La regla `traffic-jam` aparece en `properties.template.scale`.
- El radar empieza a mostrar mas replicas.
- Varias replicas pueden responder las solicitudes.
- `hud` mantiene el mismo FQDN mientras cambia el numero de replicas.

**Decir mientras suben replicas:**

> Una URL no cambia porque cambie la cantidad de contenedores. Container Apps reparte el trafico y la replica que responde puede ser distinta.

**Frase de cierre:**

> Esto es escalado horizontal gobernado por una regla declarativa. No estamos administrando un cluster ni una configuracion manual de balanceo.

---

## Acto 3: Boton Small job ×50

**Duracion:** 1 minuto

**Accion del navegador:** pulsar `Small job ×50`. No necesitas ejecutar un script de misión en este acto.

**Decir justo antes:**

> Este boton representa una carga pequena. Vamos a observar el recorrido completo: navegador, HUD, dispatch, Service Bus y, despues, crew.

**Pulsar:** `Small job ×50`.

**Observar en el navegador:**

- El panel agrega una linea con `Heist solicitado: 50 trabajos`.
- Aparece la confirmacion con `50 trabajos en la cola`.
- El numero activo puede subir a 50.
- La barra roja se llena parcialmente.
- El nivel puede subir a dos estrellas.

**Decir:**

> El browser no envia los trabajos directamente a Azure Service Bus. `hud` llama internamente a `dispatch`, y `dispatch` crea los mensajes en la cola `heists`.

**Explicar que sucede internamente:**

```text
BOTON
  -> POST /api/heist en hud
  -> POST /heist en dispatch
  -> Service Bus recibe 50 mensajes
  -> el HUD consulta /api/status
```

**Punto clave:** cada boton separa de forma visual un productor HTTP de un consumidor de cola.

---

## Acto 4: Boton Call a friend

**Duracion:** 2 minutos

**Accion del navegador:** pulsar `Call a friend` para probar la comunicacion desde el HUD.

**Accion del script:** ejecuta la misión despues del boton para comparar el acceso publico fallido de `dispatch` con la llamada interna desde `hud`.

**Decir antes:**

> Esta llamada no sale a Internet. `dispatch` tiene ingress interno y el HUD conoce su nombre dentro del entorno.

**Pulsar:** `Call a friend`.

**Observar:**

- Aparece un mensaje con el nombre de replica de `hud`.
- La URL visible es `http://dispatch`.
- Se muestra la replica de `dispatch` que responde.
- Aparece una frase de radio.

**Decir:**

> El navegador solo conoce el FQDN publico de `hud`. Desde dentro del entorno, el HUD resuelve `dispatch` por nombre y recibe una respuesta privada.

**Ejecutar la misión:**

```powershell
pwsh missions/06-call-a-friend.ps1
```

**Mostrar en la terminal:**

- El FQDN de `dispatch` contiene `.internal`.
- El intento directo desde Internet falla o no esta disponible.
- `/api/call-a-friend` en `hud` responde correctamente.

**Punto clave:** ingress interno reduce la superficie publica y simplifica service-to-service.

---

## Acto 5: Boton Start heist ×300

**Duracion:** 4 minutos

**Accion:** preparar el radar de cola y generar una carga visible para KEDA.

Puedes elegir una sola forma de producir los 300 trabajos:

- **Navegador:** pulsa `Start heist ×300`.
- **Script:** ejecuta `missions/03-wanted-keda.ps1`.

**Terminal 1:**

```powershell
pwsh tools/radar.ps1 -App crew -ShowQueue
```

**Terminal 2:**

```powershell
pwsh missions/03-wanted-keda.ps1
```

Tambien puedes pulsar manualmente el boton en el navegador:

**Pulsar:** `Start heist ×300`.

**Decir antes:**

> Ahora vamos a generar una carga que sea visible para KEDA. Esta accion no incrementa CPU ni llama directamente a `crew`; crea mensajes en una cola externa.

**Observar en el navegador:**

- El panel confirma los 300 trabajos.
- Las estrellas suben conforme crece `activeMessageCount`.
- El HUD muestra el toast `KEDA: Things are getting busy`.
- La cola cambia el nivel de busqueda.

**Observar en el radar:**

- La cola llega a aproximadamente 300 mensajes.
- KEDA consulta la cola cada diez segundos.
- Las replicas de `crew` aparecen progresivamente.
- La cola baja mientras cada worker completa trabajos.

**Ejecutar o explicar:**

```powershell
az containerapp show -n crew -g <resource-group> --query properties.template.scale -o jsonc
az containerapp replica list -n crew -g <resource-group> -o table
```

**Decir:**

> KEDA esta usando `azure-servicebus` con `messageCount: 10`. La finalidad es una replica aproximadamente por cada diez mensajes, con un minimo de cero y un maximo de diez.

**Observar los logs:**

```powershell
az containerapp logs show -n crew -g <resource-group> --type console --tail 20 --format text
```

**Punto clave:** la cola es la senal de escala; no el uso de CPU.

---

## Acto 6: Scale to zero

**Duracion:** 2 minutos

**Accion del script:** observa la cola y espera hasta que `crew` llegue a cero replicas.

**Observar en el navegador:** el HUD muestra `YOU LOST THE COPS` cuando la cola se vacia.

**Ejecutar:**

```powershell
pwsh missions/04-disappear.ps1
```

**Decir:**

> Cuando la cola llega a cero, el cooldown evita reaccionar antes de tiempo. En este laboratorio KEDA espera sesenta segundos antes de retirar replicas.

**Observar:**

- Los mensajes activos llegan a cero.
- La cola vacia coincide con el enfriamiento.
- Las replicas de `crew` desaparecen una a una.
- El HUD muestra `YOU LOST THE COPS`.
- `crew` pasa de varias replicas a cero.

**Comprobar:**

```powershell
az containerapp replica list -n crew -g <resource-group> -o table
```

**Decir:**

> El recurso no desaparece. La configuracion sigue desplegada, pero no existe replica ejecutando la carga y el coste de computacion es cero mientras `crew` permanece inactivo.

**Punto clave:** scale to zero es un mecanismo de elasticidad y coste, no una desinstalacion.

---

## Acto 7: Key Vault e Inventory

**Duracion:** 2 minutos

**Accion del script:** muestra en la terminal los nombres de secretos, variables y reglas sin revelar valores.

**Accion del navegador:** no es necesaria; este acto es principalmente de configuracion y observacion tecnica.

**Ejecutar:**

```powershell
pwsh missions/05-inventory-secrets.ps1
```

**Decir antes:**

> La cadena SAS no esta escrita dentro del contenedor ni dentro del codigo. Terraform la crea como secreto en Key Vault y Container Apps la resuelve mediante identidad gestionada.

**Observar:**

- `az containerapp secret list` muestra nombres, no valores.
- El secreto `servicebus-connection` existe en Key Vault.
- `dispatch` y `crew` usan una variable con `secretRef`.
- KEDA usa el mismo secreto como autenticacion de la escala.

**Comprobar el secreto sin mostrar su valor:**

```powershell
az keyvault secret show --vault-name <key-vault-name> --name servicebus-connection --query "{name:name, enabled:attributes.enabled, created:attributes.created}" -o table
```

**No ejecutar en vivo:**

```powershell
az keyvault secret show --name servicebus-connection --vault-name <key-vault-name> --query value
```

**Decir:**

> Esta es una buena separacion de secretos para el demo. El siguiente nivel seria eliminar la cadena SAS y usar managed identity con roles RBAC de Azure Service Bus para sender y receiver.

**Punto clave:** Key Vault protege el secreto; la identidad autoriza a quien puede leerlo.

---

## Acto 8: Revision y cambio de vehiculo

**Duracion:** 4 minutos

**Accion del script:** crea la revision nueva, configura el label y cambia el reparto de trafico.

**Accion del navegador:** recarga el HUD despues de cada cambio para observar visualmente el vehículo, el tema y la revisión atendida.

**Ejecutar:**

```powershell
pwsh missions/07-new-vehicle-revisions.ps1
```

**Decir antes:**

> Las revisiones permiten desplegar sin reemplazar inmediatamente a todos los usuarios. Vamos a crear una revision nueva con un vehiculo y tema distintos.

**Observar en cada pausa:**

- `hud--v1` conserva el 100% del trafico.
- `hud--v2` se crea con el vehiculo `Infernus rosa` y tema `sunset`.
- El label `green` permite una URL privada para probarla.
- El reparto 90/10 envia una fraccion a la revision nueva.
- El reparto 100/0 promociona `v2`.

**Probar la revision green con 0% de trafico publico:**

Antes del reparto 90/10, abre la URL privada con el Swagger de la revision:

```powershell
$domain = terraform -chdir=infra output -raw environment_domain
Start-Process "https://hud---green.$domain/swagger"
```

URL del despliegue actual:

```text
https://hud---green.purplecoast-bb13c825.spaincentral.azurecontainerapps.io/swagger
```

Comprueba tambien los metadatos:

```powershell
Invoke-RestMethod "https://hud---green.purplecoast-bb13c825.spaincentral.azurecontainerapps.io/api/whoami" |
    Format-List
```

Debe responder `hud--v2`, `Infernus rosa` y `sunset`. Esta prueba privada no modifica el porcentaje de trafico publico.

**Pulsar en el navegador:** si el navegador sigue abierto, recargarlo despues de cada reparto y observar:

- El nombre del vehiculo cambia.
- El tema cambia a sunset.
- `REV` puede mostrar `v1` o `v2`.
- `REPLICA` sigue perteneciendo a `hud`.

**Ejecutar manualmente:**

```powershell
az containerapp revision list -n hud -g <resource-group> --query "[].{revision:name,active:properties.active,traffic:properties.trafficWeight}" -o table
```

**Frase de cierre:**

> Podemos validar primero, enviar trafico gradualmente y volver al 100% solo cuando el resultado es correcto.

**Punto clave:** revision no significa recrear el contenedor desde cero; significa conservar una instantanea desplegable.

---

## Acto 9: Revision fallida y observabilidad

**Duracion:** 3 minutos

**Accion del script:** crea la revision fallida, consulta su estado y recopila logs y datos de observabilidad.

**Accion del navegador:** no navegues a `hud--busted`; conserva el acceso a `hud--v2` y observa que el usuario publico no queda afectado.

**Ejecutar:**

```powershell
pwsh missions/08-mission-failed.ps1
```

**Decir antes:**

> Ahora introducimos una revision defectuosa. La variable `CRASH_ON_START=true` hace que el proceso termine al arrancar. La revision nueva recibe cero por ciento de trafico.

**Observar:**

- `hud--v2` sigue atendiendo al publico.
- `hud--busted` aparece como revision activa pero no recibe trafico.
- Los logs de sistema muestran eventos de plataforma.
- Los logs de consola muestran el mensaje de fallo.
- KQL permite filtrar por revision.

**Ejecutar:**

```powershell
az monitor app-insights component show --app <application-insights-name> -g <resource-group> --query "{name:name, workspaceResourceId:workspaceResourceId}" -o table
```

**Consulta KQL:**

```kusto
ContainerAppConsoleLogs_CL
| where RevisionName_s == "hud--busted"
| project TimeGenerated, Log_s
| order by TimeGenerated desc
| take 10
```

**Decir:**

> Application Insights esta vinculado al mismo Log Analytics workspace que recibe los logs del entorno. Para esta demo consultamos las tablas de Container Apps directamente desde el workspace.

**Punto clave:** aislar una revision permite diagnosticar sin afectar a todos los usuarios.

---

## Acto 10: HTTP 502 y recuperacion

**Duracion:** 1 minuto

**Accion:** solo si necesitas extender la demo de errores.

**Accion del navegador:** pulsa `Call a friend` para provocar y observar el error HTTP 502.

**Accion del script:** usa este bloque solo si quieres comprobar o restaurar el estado de `dispatch` con Azure CLI.

**Detener temporalmente `dispatch`:**

Deshabilita solo el ingress interno; la aplicación y sus réplicas no se eliminan:

```powershell
az containerapp ingress disable -n dispatch -g <resource-group>
```

Puedes comprobar que `dispatch` ya no tiene ingress público ni interno:

```powershell
az containerapp show -n dispatch -g <resource-group> --query properties.configuration.ingress -o jsonc
```

**Pulsar:** `Call a friend`.

**Observar:**

- El HUD muestra `Dispatch is not answering`.
- El endpoint devuelve HTTP 502.
- El frontend no queda completamente bloqueado.

**Decir:**

> Un servicio interno puede fallar. La aplicacion publica mantiene su interfaz y transforma el error en una respuesta explicita en vez de perder toda la experiencia.

**Restaurar `dispatch`:**

```powershell
az containerapp ingress enable -n dispatch -g <resource-group> --type internal --target-port 8080 --transport auto
```

Comprueba el estado y vuelve a pulsar `Call a friend`:

```powershell
az containerapp show -n dispatch -g <resource-group> --query properties.configuration.ingress -o jsonc
```

No termina el ensayo hasta confirmar que `dispatch` vuelve a responder.

---

## Acto 11: Cierre

**Duracion:** 1 minuto

**Frases sugeridas:**

> Hemos visto una aplicacion publica, una comunicacion interna, una cola externa, escalado HTTP, escalado por KEDA, scale to zero, secretos, revisiones y observabilidad. Container Apps permite esta arquitectura sin que tengamos que administrar nodos, control planes, pods o balanceadores directamente. Azure sigue ofreciendo los conceptos necesarios de produccion: identidades, secretos, reglas de escalado, revisiones, logs y redes internas.

**Mostrar el resultado final:**

- El HUD puede seguir recibiendo trafico.
- `dispatch` puede seguir funcionando internamente.
- `crew` puede estar a cero replicas.
- La infraestructura puede seguir desplegada para ensayar.

**Cerrar o limpiar:**

```powershell
pwsh missions/99-cleanup.ps1
```

Solo ejecutar al final del ensayo o evento.

---

## Respaldo offline

**Accion local:** inicia `dispatch` y `hud` sin Azure para ensayar la narracion y el recorrido visual del navegador.

Si Azure o la conexion no estan disponibles:

**Terminal 1:**

```powershell
cd apps/dispatch
$env:ASPNETCORE_URLS='http://localhost:8081'
dotnet run
```

**Terminal 2:**

```powershell
cd apps/hud
$env:ASPNETCORE_URLS='http://localhost:8080'
$env:DISPATCH_URL='http://localhost:8081'
dotnet run
```

Abrir:

```text
http://localhost:8080
```

**Limitaciones:**

- Los botones del HUD siguen funcionando.
- La cola se simula en memoria.
- No se pueden demostrar replicas reales de `crew`.
- No se puede demostrar KEDA real.
- Key Vault, Service Bus y revisiones en Azure no estan disponibles.

Usa este modo para ensayar narracion visual y el recorrido del navegador, no como sustituto completo de la presentacion Azure.
