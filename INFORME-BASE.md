# Informe EP3 — MesaTech Cloud: seguimiento operativo con Apache Kafka (BASE)

> Base generada a partir de una **ejecución real en local** (Docker) el 2026-12-01 (UTC).
> Completar los campos marcados con **[COMPLETAR]** con los datos de AWS del equipo antes de entregar.

## 1. Versiones, infraestructura y propietarios

| Componente | Versión / dato |
|---|---|
| Spring Boot | 4.1.1 (Gradle 9.7.1, Java 17) |
| Spring Kafka / kafka-clients | 4.1.1 / 4.2.1 (`spring-boot-starter-kafka`, igual que el profesor) |
| Kafka / ZooKeeper | Confluent `cp-kafka:7.9.0` / `cp-zookeeper:7.9.0` (guía del profesor) |
| Kafka UI | `provectuslabs/kafka-ui:v0.7.2` (puerto 8090) |
| RabbitMQ | flujo EP2 sin cambios (`catalogo.exchange` → `solicitudes.catalogo.queue`) |
| Commit evaluado | **[COMPLETAR: hash]** |

| Servicio | EC2 | RDS propietario | Tablas EP3 |
|---|---|---|---|
| catalogo-service | **[COMPLETAR]** | **[COMPLETAR]** `mesatech_catalogo` | `revisiones_prioridad` |
| solicitudes-service | **[COMPLETAR]** | **[COMPLETAR]** `mesatech_solicitudes` | `atencion_solicitudes`, `historial_estados` |
| Kafka + ZooKeeper + UI | **[COMPLETAR]** | — | — |

## 2. Tópicos, keys y grupos

| Tópico | Particiones | Origen (operación real) | Key | Consumer group | Concurrencia |
|---|---|---|---|---|---|
| `solicitudes.creadas` | 3 | `POST /v1/solicitudes` | `solicitud-{id}` | `solicitudes-atencion-group` | 3 |
| `solicitudes.estado-cambiado` | 3 | `PUT /v1/solicitudes/{id}/estado` | `solicitud-{id}` | `solicitudes-seguimiento-group` | 3 |
| `catalogo.prioridad-cambiada` | 3 | `PUT /v1/catalogo/categorias/{id}` (si cambia `prioridad`) | `categoria-{id}` | `catalogo-revision-group` | 3 |
| `mesatech.eventos-rechazados` | 3 | `DeadLetterPublishingRecoverer` | key original | — | — |

**Por qué esa key:** todos los eventos de una misma solicitud (creación y cambios de estado) o de una misma categoría van a la
misma partición, así que Kafka los entrega **en orden**. **Por qué concurrencia 3:** hay 3 particiones y el paralelismo máximo
de un grupo es igual al número de particiones, por lo que cada hilo recibe una partición.

**Dónde están los listeners:** cada servicio consume los eventos que produce y escribe solo en **su propio RDS**. No hace falta
un servicio ni una EC2 extra.

## 3. Contratos (DTO) y validación

Todos los contratos llevan `eventId` (UUID, el identificador del evento), el id de la entidad, `fechaEvento` (Instant UTC) y los
datos que necesita la regla. No llevan título, descripción ni usuario, para que no viajen datos personales.

| DTO | Campo | Restricción | Justificación |
|---|---|---|---|
| todos | `eventId` | `@NotBlank @Pattern(UUID 36)` | identifica el evento; trazabilidad e idempotencia (columna única) |
| todos | `fechaEvento` | `@NotNull` | momento de la operación |
| SolicitudCreadaEvento | `solicitudId` | `@NotNull @Positive` | entidad afectada; los ids de BD son > 0 |
| | `prioridad` | `@NotBlank @Pattern(ALTA\|MEDIA\|BAJA)` | dominio de negocio usado por la regla |
| | `categoriaId` | `@Positive` (opcional) | una solicitud puede no tener categoría |
| EstadoCambiadoEvento | `estadoAnterior`, `estadoNuevo` | `@NotBlank @Pattern(CREADA\|ASIGNADA\|EN_PROCESO\|RESUELTA\|CERRADA\|CANCELADA)` | estados válidos de MesaTech |
| PrioridadCambiadaEvento | `categoriaId` | `@NotNull @Positive` | entidad afectada |
| | `prioridadAnterior`, `prioridadNueva` | `@NotBlank @Size(max=30) @Pattern(letras y espacios)` | nombres de texto; los espacios se aceptan porque la regla de formato los evalúa |

El listener recibe el DTO tipado con `@Valid @Payload`. Si no cumple el contrato, **no se llama al service** (no se escribe
en el RDS), el log registra `KAFKA_RECHAZO ... campo=<campo> motivo="<mensaje>"` y el evento se publica en
`mesatech.eventos-rechazados` (con headers del tópico, partición, offset y grupo originales). Los datos inválidos **no se reintentan**.
Los fallos transitorios (por ejemplo, RDS caído) se reintentan **2 veces con 1 s de espera** (`FixedBackOff(1000, 2)`) antes de ir a rechazos.
Los eventos repetidos con el mismo `eventId` se ignoran (`DUPLICADO_IGNORADO`).

Archivos de prueba en `pruebas/`:

| Tópico | Válido | Inválido (JSON bien formado, valor que rompe el contrato) |
|---|---|---|
| solicitudes.creadas | `solicitud-creada-valido.json` | `solicitud-creada-invalido.json` → `prioridad: "URGENTE"` |
| solicitudes.estado-cambiado | `estado-cambiado-valido.json` | `estado-cambiado-invalido.json` → `estadoNuevo: "PAUSADA"` |
| catalogo.prioridad-cambiada | `prioridad-cambiada-valido.json` | `prioridad-cambiada-invalido.json` → `prioridadNueva: "   "` |

## 4. Pruebas de aceptación (ejecución real)

### 4.1 Continuidad EP2 — `evidencias/01-continuidad-y-creacion.txt`
| Entrada | Esperado | Obtenido | Evidencia |
|---|---|---|---|
| `POST /v1/catalogo/categorias` "Redes" | categoría guardada en RDS Catálogo, ACK de RabbitMQ y réplica en Solicitudes | id=1; `Confirmación ACK recibida`; aparece en `/v1/solicitudes/categorias` | 01-continuidad… + log |
| `POST /v1/solicitudes` con `categoriaId=1` | solicitud creada usando la categoría replicada | id=1, estado CREADA | 01-continuidad… |
| v1/v2 y rechazo sin token (React → API Gateway → BFF) | 200 con token y 401 sin token | **[COMPLETAR en AWS]** | captura |

### 4.2 Tres flujos y sus dos resultados — `evidencias/02-*.txt`, `evidencias/04-filas-rds.txt`
| Regla | Entrada | Decisión del service | Key / partición / offset | Fila en RDS |
|---|---|---|---|---|
| Creación | solicitud 1, ALTA | **PREFERENTE** | solicitud-1 / P2 / 0 | `atencion_solicitudes` |
| Creación | solicitud 2, MEDIA | **NORMAL** | solicitud-2 / P1 / 0 | `atencion_solicitudes` |
| Estado | solicitud 1, CREADA→ASIGNADA | **EN_SEGUIMIENTO** | solicitud-1 / P2 / 0 | `historial_estados` |
| Estado | solicitud 1, EN_PROCESO→RESUELTA | **SALIO_DE_ATENCION** | solicitud-1 / P2 / 2 | `historial_estados` |
| Prioridad | categoría 1, `ALTA`→`" alta "` | **CORRECCION_FORMATO** | categoria-1 / P0 / 0 | `revisiones_prioridad` |
| Prioridad | categoría 1, `" alta "`→`MEDIA` | **REQUIERE_REVISION** | categoria-1 / P0 / 1 | `revisiones_prioridad` |

**Afinidad de key y orden:** la solicitud 1 pasó por CREADA→ASIGNADA→EN_PROCESO→RESUELTA→CERRADA. Sus 4 eventos de estado cayeron
en **partición 2 con offsets 0, 1, 2 y 3**, y el historial muestra el estado anterior y el nuevo en ese orden.

### 4.3 Validación — `evidencias/03-validacion.txt`, `evidencias/04-filas-rds.txt`
| Tópico (key) | Inválido → motivo registrado | Escritura del inválido | Válido siguiente, misma key |
|---|---|---|---|
| solicitudes.creadas (solicitud-9001) | `campo=prioridad motivo="debe ser ALTA, MEDIA o BAJA"` | 0 filas | P2 offset 2 → GUARDADO PREFERENTE |
| solicitudes.estado-cambiado (solicitud-9001) | `campo=estadoNuevo motivo="debe ser un estado valido de MesaTech"` | 0 filas | P2 offset 5 → GUARDADO SALIO_DE_ATENCION |
| catalogo.prioridad-cambiada (categoria-501) | `campo=prioridadNueva motivo="es obligatorio"` | 0 filas | P1 offset 1 → GUARDADO REQUIERE_REVISION |

### 4.4 Particiones y asignaciones — `evidencias/06-asignacion-concurrencia-3.txt`
Con concurrencia 3, Spring Kafka registra `partitions assigned: [solicitudes.creadas-0]`, `[-1]` y `[-2]`: un consumidor distinto
por partición (también en `kafka-consumer-groups --describe`, columna CONSUMER-ID). Con concurrencia 1, un solo consumidor
recibe `[solicitudes.creadas-0, -1, -2]`. Hubo actividad en las 3 particiones (ver offsets en la tabla de lag).

## 5. Incidente de consumer lag (`solicitudes.creadas`, grupo `solicitudes-atencion-group`)

Se agregó un retardo artificial de 50 ms por evento (`KAFKA_RETARDO_MS=50`), como el `SlowConsumer` de la guía 3.3.2, y se
publicó un lote de **600 eventos** con las **mismas 30 keys** (`kafka/lote-carga.sh`). Lag = LOG-END-OFFSET − CURRENT-OFFSET.
Mientras duró el incidente, los otros dos tópicos se procesaron al instante (`evidencias/05-lag-operaciones-c1.txt`).

**Concurrencia 1** (`evidencias/05-lag-concurrencia-1.txt`)

| Hora UTC | P0 cur/leo/lag | P1 cur/leo/lag | P2 cur/leo/lag | Total |
|---|---|---|---|---|
| 00:51:40 (antes) | 1/1/0 | 1/1/0 | 3/3/0 | 0 |
| 00:51:44 (pendiente) | 1/161/160 | 1/261/260 | 3/183/180 | 600 |
| 00:52:06 | 81/161/80 | 110/261/151 | 93/183/90 | 321 |
| 00:52:25 | 135/161/26 | 219/261/42 | 156/183/27 | 95 |
| 00:52:32 (recuperado) | 161/161/0 | 261/261/0 | 183/183/0 | 0 |

**Concurrencia 3** (`evidencias/06-lag-concurrencia-3.txt`)

| Hora UTC | P0 cur/leo/lag | P1 cur/leo/lag | P2 cur/leo/lag | Total |
|---|---|---|---|---|
| 00:53:40 (antes) | 161/161/0 | 261/261/0 | 183/183/0 | 0 |
| 00:53:44 (pendiente) | 161/321/160 | 261/521/260 | 183/363/180 | 600 |
| 00:53:54 | 270/321/51 | 370/521/151 | 292/363/71 | 273 |
| 00:53:58 | 321/321/0 | 370/521/151 | 292/363/71 | 222 |
| 00:54:06 (recuperado) | 321/321/0 | 521/521/0 | 363/363/0 | 0 |

| | Concurrencia 1 | Concurrencia 3 |
|---|---|---|
| Volumen | 600 eventos | 600 eventos |
| Asignación | 1 consumidor con P0, P1 y P2 | 1 consumidor por partición |
| Tiempo de recuperación (muestreo cada ~4 s) | ~48 s (00:51:44 → 00:52:32) | ~22 s (00:53:44 → 00:54:06) |
| Tasa de lectura observada | ~12,5 eventos/s | ~27 eventos/s |

**Interpretación:**
- Con 3 hilos, las particiones se procesan en paralelo y el tiempo baja aproximadamente a la mitad.
- No llega a ser 3 veces más rápido porque las keys no se reparten parejo: **la partición 1 acumula 260 de los 600 eventos** y es la última en recuperarse (cuello de botella).
- El lag baja en escalones porque el offset se confirma al terminar cada lote de `poll` (hasta 500 registros).
- Comprobación cruzada con el RDS: `atencion_solicitudes` tiene **600 filas por cada lote** (eventId `6b0e1a1c-…` con concurrencia 1 y `6b0e1a94-…` con concurrencia 3). Es decir, se procesaron todos los eventos sin pérdidas ni duplicados, y no hubo `KAFKA_RECHAZO` en `solicitudes.creadas` durante el incidente.

**Si el lag de una partición sigue alto, el operador revisaría:**
- si el consumidor de esa partición está vivo (CONSUMER-ID en `--describe`);
- si hay `KAFKA_FALLO` o `KAFKA_RECHAZO` repetidos en esa partición;
- si el RDS está lento o caído;
- si hay una key "caliente" que concentra los eventos;
- si conviene escalar: más instancias, hasta 3 consumidores por grupo.

## 6. Operación y logs — `evidencias/operacion.log`

Cada línea trae: fecha **UTC**, nivel, servicio, grupo, tópico, partición, offset, key, eventId y resultado. Los tipos de línea son:
- `KAFKA_ENVIO`: confirmado o fallido.
- `KAFKA_CONSUMO`: se escribe después de guardar e incluye la decisión.
- `KAFKA_FALLO`: cada intento fallido.
- `KAFKA_RECHAZO`: lleva campo, motivo y destino.

Los logs no muestran tokens, contraseñas ni el contenido de la solicitud.

**Reconstruir un éxito** (`grep 65e3ac6f-9335-435e-ba10-2fc04cbfc9c3 evidencias/operacion.log`):
```
2026-12-01T00:44:36.111Z INFO KAFKA_ENVIO servicio=solicitudes-service topico=solicitudes.creadas particion=2 offset=0 key=solicitud-1 eventId=65e3ac6f-... resultado=CONFIRMADO
2026-12-01T00:44:36.542Z INFO KAFKA_CONSUMO servicio=solicitudes-service grupo=solicitudes-atencion-group topico=solicitudes.creadas particion=2 offset=0 key=solicitud-1 eventId=65e3ac6f-... resultado=GUARDADO decision=PREFERENTE
```
Se verifica en el RDS con `select * from atencion_solicitudes where event_id='65e3ac6f-9335-435e-ba10-2fc04cbfc9c3'`
(particion=2, offset_kafka=0, tipo_atencion=PREFERENTE).

**Diagnosticar un rechazo** (`grep a1b2c3d4-0002-4000-8000-000000009001 evidencias/operacion.log`):
```
2026-12-01T00:45:15.475Z WARN KAFKA_RECHAZO servicio=solicitudes-service grupo=solicitudes-atencion-group topico=solicitudes.creadas particion=2 offset=1 key=solicitud-9001 eventId=a1b2c3d4-0002-... resultado=RECHAZADO campo=prioridad motivo="debe ser ALTA, MEDIA o BAJA" destino=mesatech.eventos-rechazados
```
El evento original queda en `mesatech.eventos-rechazados` (se puede ver en Kafka UI) y no tiene fila en el RDS.
