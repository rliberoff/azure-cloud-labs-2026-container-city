# Guía de las aplicaciones en la demo

Esta guía explica qué hacen las tres aplicaciones desplegadas en Azure Container Apps y qué sucede cuando se usan los controles del HUD durante la presentación.

## Arquitectura visible

```text
             Usuario / Navegador
                     |
                     │ HTTPS
                     |
             ┌───────▼────────┐    http://dispatch      ┌──────────────┐
             │  hud           │ ───────────────────────►│  dispatch    │
             │  interfaz demo │   (ingress interno)     │  API y cola  │
             │  ingress EXT   │                         └──────┬───────┘
             └────────────────┘                                │ envía trabajos
                                                        ┌──────▼───────┐
                                                        │  Service Bus │
                                                        │  cola heists │
                                                        └──────┬───────┘
                                                               │ KEDA  azure-servicebus
                                                        ┌──────▼───────┐
                                                        │  crew        │
                                                        │  worker      │
                                                        │  sin ingress │
                                                        │  0 → 10 → 0  │
                                                        └──────────────┘
```

- `hud` recibe al usuario por Internet y muestra el estado del escenario.
- `dispatch` recibe llamadas internas desde `hud` y administra los trabajos.
- `crew` consume trabajos en segundo plano y no tiene ingress público.
- Service Bus mantiene los trabajos pendientes.
- KEDA controla cuántas réplicas de `crew` deben existir.

---

## HUD

### Qué es

`hud` es la aplicación pública de la demo. En la infraestructura tiene:

- ingress externo;
- una URL HTTPS administrada por Container Apps;
- escalado basado en peticiones HTTP concurrentes;
- modo de revisiones múltiples;
- entre una y diez réplicas;
- acceso interno al nombre `dispatch`.

El frontend se sirve desde `apps/hud/wwwroot/index.html` y sus API están implementadas en `apps/hud/Program.cs`.

### Información que muestra

#### LEVEL

Muestra un nivel derivado de las estrellas de búsqueda, con un mínimo visual de 01.

#### REV

Muestra la revisión que respondió a `whoami`. Por ejemplo:

- `v1` en la revisión inicial;
- `v2` después del despliegue del nuevo vehículo;
- `busted` en la revisión que falla al arrancar.

Esto permite explicar que una revisión es una instantánea de configuración y que el tráfico puede distribuirse entre varias revisiones.

#### REPLICA

Muestra los últimos caracteres del nombre de la réplica que atendió la petición. Las solicitudes pueden llegar a replicas distintas.

Esto sirve para explicar escalado horizontal y distribución de carga.

#### Estrellas

Las estrellas representan la cantidad de mensajes activos en la cola:

| Mensajes activos | Wanted level |
| ---: | ---: |
| 0 | 0 estrellas |
| 1 a 9 | 1 estrella |
| 10 a 49 | 2 estrellas |
| 50 a 149 | 3 estrellas |
| 150 a 399 | 4 estrellas |
| 400 o más | 5 estrellas |

El navegador actualiza el estado cada dos segundos llamando a `/api/status`.

#### Vehículo actual

El campo muestra la variable de entorno `VEHICLE`, como `Sedán gris de alquiler` o `Infernus rosa`.

El tema visual viene de `THEME`:

- `night` usa el tema inicial;
- `sunset` cambia el tema visual y aparece después de crear la revisión `v2`.

#### App, revisión, réplica y tema

La tarjeta del vehículo muestra los metadatos devueltos por `/api/whoami`:

```json
{
  "app": "hud",
  "revision": "hud--v1",
  "replica": "hud--v1-replica-...",
  "vehicle": "Sedán gris de alquiler",
  "theme": "night"
}
```

### Botón: Call a friend

**Ubicación:** tarjeta `Tu vehículo actual`.

**Qué hace:** ejecuta `callFriend()` en el navegador y llama a:

```text
GET /api/call-a-friend
```

Dentro de `hud`, esa API usa la variable `DISPATCH_URL=http://dispatch` y envía una petición HTTP a:

```text
GET http://dispatch/ping
```

`dispatch` devuelve su nombre de aplicación, revisión, réplica y una frase de radio.

**Qué muestra el HUD:**

```text
Réplica del HUD -> http://dispatch
                   responde una réplica de dispatch
```

**Qué explicar:**

- `dispatch` tiene ingress interno.
- El browser no llama directamente a `dispatch`.
- `hud` llama a `dispatch` desde dentro del entorno Container Apps.
- El nombre `dispatch` funciona como descubrimiento de servicio.
- No hace falta una IP pública ni DNS público para esta comunicación.

**Comportamiento ante un error:**

- Si `dispatch` no responde, `hud` devuelve HTTP 502.
- El frontend muestra el detalle de la falla.
- Esto demuestra que el caller depende de un servicio interno y que debe manejar errores de servicio.

### Botones: Start heist ×300 y Small job ×50

**Ubicación:** tarjeta `Police scanner`.

**Qué hacen:** llaman desde el navegador a:

```text
POST /api/heist?count=300
POST /api/heist?count=50
```

El valor enviado es el número de trabajos que se desean crear.

El frontend limita cada acción a:

- 300 trabajos en `Start heist ×300`;
- 50 trabajos en `Small job ×50`.

Internamente `hud` reenvía la petición a:

```text
POST http://dispatch/heist?count=<cantidad>
```

**Qué hace `dispatch`:**

- Recibe el total solicitado.
- Limita el valor entre 1 y `MAX_HEIST`, cuyo máximo por defecto es 1000.
- Crea mensajes con un número de trabajo y un objetivo aleatorio.
- Los envía en lotes a la cola `heists` de Azure Service Bus.
- Invalida su caché de profundidad para consultar la cola actualizada.

**Qué se debe observar:**

1. El registro del botón aparece en el panel del navegador.
2. El HUD muestra el número de trabajos confirmados.
3. Las estrellas empiezan a subir según el tamaño de la cola.
4. KEDA detecta los mensajes y empieza a crear réplicas de `crew`.
5. `crew` recibe trabajos, espera varios segundos y los completa.
6. Cuando la cola baja, el nivel de búsqueda baja y las réplicas pueden regresar a cero.

**Qué explica cada botón:**

- `×300` produce carga suficiente para provocar varias replicas de `crew`.
- `×50` permite demostrar el segundo nivel de búsqueda sin saturar la cola.
- Ambos permiten separar visualmente el productor (`dispatch`) del consumidor (`crew`).

### Polling del Police Scanner

Aunque no exista un botón para refrescarlo, el navegador consulta el estado cada dos segundos:

```text
GET /api/status
```

La respuesta contiene:

- `queue`: nombre de la cola;
- `active`: mensajes activos;
- `wanted`: número de estrellas;
- `mode`: `servicebus` o `simulated`;
- `answered_by`: réplica de `dispatch` que respondió.

`dispatch` obtiene la profundidad real de Service Bus o usa una cola en memoria si no tiene cadena de conexión.

### Toast de KEDA

Cuando la cantidad de mensajes aumenta entre dos consultas, el HUD muestra:

```text
KEDA: Things are getting busy… calling the crew.
```

Esto representa visualmente que la carga externa cambió y que KEDA debe reaccionar.

### Banner: YOU LOST THE COPS

Cuando hubo actividad, la cola vuelve a cero y el estado de `dispatch` cambia a un nivel sin trabajos, el HUD muestra:

```text
YOU LOST THE COPS
```

La señal real detrás del banner es que no quedan mensajes activos para ejecutar.

KEDA espera el `cooldownPeriod` configurado, que en este laboratorio es de 60 segundos, antes de retirar todas las replicas de `crew`.

---

## DISPATCH

### Rol de dispatch

`dispatch` es una API interna que actúa como puente entre el navegador y Azure Service Bus.

Tiene ingress interno y solo debería ser accesible desde dentro del entorno Container Apps.

En Azure, su URL interna típica tiene el formato:

```text
http://dispatch
```

### Endpoints

#### GET /healthz

Devuelve si el contenedor está vivo.

```json
{"ok":true}
```

Container Apps usa esta ruta como probe de readiness y liveness.

#### GET /ping

Devuelve qué réplica respondió y qué revisión está ejecutándose.

```json
{
  "from": "dispatch",
  "revision": "dispatch--...",
  "replica": "dispatch--...",
  "radio": "10-4, I'm on my way.",
  "mode": "servicebus"
}
```

Es el endpoint usado por el botón `Call a friend`.

#### GET /status

Consulta el estado de la cola y devuelve el nivel de búsqueda.

Si usa Service Bus:

- llama a la API REST de Service Bus;
- obtiene `activeMessageCount`;
- convierte el total a cero a cinco estrellas.

Si no tiene `SERVICEBUS_CONNECTION`:

- usa una cola en memoria;
- decrece aproximadamente cuatro trabajos por segundo;
- devuelve `mode: simulated`.

Este modo permite ensayar localmente sin Azure.

#### POST /heist

Recibe `count` como parámetro y crea mensajes.

Cada mensaje contiene:

```json
{
  "job": 1,
  "target": "Vice Bank"
}
```

Los objetivos posibles incluyen bancos, casinos, puertos, almacenes y otros escenarios de la ciudad.

### Secretos

`dispatch` recibe la cadena SAS de Service Bus mediante `SERVICEBUS_CONNECTION` como variable de entorno con `secretRef`.

El secreto no está definido como texto plano en `dispatch`:

1. Terraform lo crea en Azure Key Vault.
2. Container Apps lo resuelve con una identidad gestionada asignada por usuario.
3. `dispatch` recibe su valor en una variable de entorno.
4. El secreto se usa para enviar trabajos y consultar la cola.

### Qué demostrar con dispatch

- `dispatch` no tiene ingress público.
- Una app puede llamar a otra por nombre de app.
- Un servicio interno puede actuar como adapter a un recurso externo.
- Los secretos se separan de la imagen.
- El modo simulado permite ensayar sin Azure.

---

## CREW

### Rol de crew

`crew` es un worker de consola que consume mensajes de Service Bus. No expone HTTP ni tiene ingress.

Container Apps puede ejecutarlo como cero o varias replicas según las reglas de KEDA.

### Ciclo de trabajo

1. KEDA detecta que existen mensajes en `heists`.
2. Container Apps crea replicas de `crew`.
3. Cada réplica lee un mensaje a la vez.
4. Extrae `job` y `target` del cuerpo JSON.
5. Espera el tiempo definido por `WORK_SECONDS`.
6. Completa el mensaje en Service Bus.
7. Espera otro mensaje hasta que no quede trabajo.

El tiempo de trabajo predeterminado es tres segundos.

### Ejemplo de log

```text
[replica] KEDA: Things are getting busy... a new crew member joins the job.
[replica] $$ job #42 done at Neon Arcade (total by me: 1)
```

Los logs permiten relacionar:

- el nombre de la replica;
- el trabajo procesado;
- el destino seleccionado;
- el total completado por esa replica.

### Escalado KEDA

La regla usa:

```text
type: azure-servicebus
queueName: heists
messageCount: 10
minReplicas: 0
maxReplicas: 10
pollingInterval: 10 segundos
cooldownPeriod: 60 segundos
```

La intención del `messageCount: 10` es una replica aproximadamente por cada diez mensajes activos.

Ejemplos orientativos:

| Mensajes activos | Réplicas deseadas |
| ---: | ---: |
| 0 | 0 |
| 10 | 1 |
| 50 | 5 |
| 300 | 10 |
| 1000 | 10 como máximo |

Los valores reales pueden variar durante el procesamiento, el cooldown y el ajuste de KEDA.

### Scale to zero

Cuando ya no quedan mensajes:

1. KEDA mantiene el estado inactivo durante el periodo de cooldown.
2. Container Apps deja de crear replicas nuevas.
3. Las replicas existentes terminan su trabajo actual.
4. Container Apps recibe la señal de escala y elimina las replicas.
5. `crew` registra su salida y el coste de computacion pasa a cero.

El proceso conserva los mensajes ya retirados hasta que `crew` los completa, por lo que puede haber mensajes activos y replicas incluso después de pulsar un botón.

### Qué demostrar con crew

- Sin ingress público, pero con una carga de trabajo externa.
- Escalado basado en una cola, no en CPU ni memoria.
- Escala desde cero hasta diez replicas.
- Escala de vuelta a cero sin eliminar la aplicación ni su configuración.
- Separación entre productor, cola y consumidores.

---

## Key Vault

Key Vault se usa para guardar la cadena SAS de Azure Service Bus.

La arquitectura de secretos es:

```text
Terraform
  -> crea Key Vault
  -> crea el secreto servicebus-connection
  -> asigna Key Vault Secrets User
  -> Container Apps recibe la referencia al secreto
  -> dispatch y crew obtienen SERVICEBUS_CONNECTION
```

La cadena no se incluye como texto plano en el código de las aplicaciones.

Durante la misión de secretos se puede mostrar:

```powershell
az keyvault secret show --vault-name <key-vault> --name servicebus-connection --query "{name:name,enabled:attributes.enabled,created:attributes.created}" -o table
```

El comando muestra metadatos del secreto. No debe usarse `az keyvault secret show --value` en vivo para exponer la cadena SAS.

Una evolución natural es reemplazar la cadena SAS por managed identity y roles RBAC de Azure Service Bus.

---

## Application Insights y observabilidad

Application Insights está vinculado al Log Analytics workspace usado por el entorno Container Apps.

Permite explicar:

- dónde se envían las consultas de telemetría;
- cómo separar APM de los logs de plataforma;
- que el workspace es el destino común de datos;
- que el SDK u OpenTelemetry pueden instrumentar aplicaciones futuras.

Las aplicaciones actuales no contienen instrumentación SDK; la demo de logs obtiene los logs del entorno y las consolas de los contenedores.

Ejemplo de KQL usado para revisar una revisión que no arrancó:

```kusto
ContainerAppConsoleLogs_CL
| where RevisionName_s == "hud--busted"
| project TimeGenerated, Log_s
| order by TimeGenerated desc
| take 10
```

---

## Guion rápido para presentar el HUD

### 1. Mostrar ingress y réplicas

Explicar que el navegador ya llegó por HTTPS al FQDN público de `hud`.

### 2. Pulsar Call a friend

Explicar ingress interno y comunicación entre `hud` y `dispatch`.

### 3. Pulsar Small job ×50

Explicar que `dispatch` agrega trabajos a Service Bus y que el nivel de búsqueda puede subir.

### 4. Pulsar Start heist ×300

Explicar que la carga pasa a KEDA y que pueden aparecer varias replicas de `crew`.

### 5. Abrir el radar

```powershell
pwsh tools/radar.ps1 -App crew -ShowQueue
```

Relacionar mensajes activos y replicas en una única vista.

### 6. Esperar el escale a cero

Dejar que la cola se vacíe y explicar cooldown, cero replicas y coste sin cómputo.

### 7. Mostrar secretos

Ejecutar la misión 05 y relacionar Key Vault, managed identity y secretRef.

### 8. Mostrar revisiones

Ejecutar la misión 07 y observar las etiquetas, el reparto de tráfico y el cambio de vehículo.

### 9. Mostrar logs y KQL

Ejecutar la misión 08 y explicar cómo aislar una revisión rota sin quitar el tráfico público de la revisión estable.

---

## Modo offline

Si no existe `SERVICEBUS_CONNECTION`, `dispatch` cambia automáticamente a modo simulado.

En ese modo:

- los trabajos viven en memoria;
- la cola pierde aproximadamente cuatro trabajos por segundo;
- el HUD continúa funcionando;
- no aparecen replicas reales de `crew`;
- no se puede demostrar KEDA contra Azure.

Este modo sirve como plan C para revisar el interfaz y el flujo visual cuando no hay acceso al entorno Azure.
