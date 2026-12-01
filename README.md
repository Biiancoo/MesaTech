# MesaTech Cloud — EP3: Kafka + RabbitMQ

Continuación de la EP2. Se agregan **3 flujos Kafka** (3 particiones cada uno) siguiendo el patrón de los repos del profesor
(`seccion-1-kafka-basico` y `kafka-persistencia-mysql-seccion-1`). **El flujo de categorías por RabbitMQ no se modificó.**

| Hecho de negocio | Servicio dueño (productor y consumidor) | Tópico | Key | Tabla de resultado (RDS propio) |
|---|---|---|---|---|
| Se crea una solicitud | solicitudes-service | `solicitudes.creadas` | `solicitud-{id}` | `atencion_solicitudes` |
| Una solicitud cambia de estado | solicitudes-service | `solicitudes.estado-cambiado` | `solicitud-{id}` | `historial_estados` |
| Cambia la prioridad de una categoría | catalogo-service | `catalogo.prioridad-cambiada` | `categoria-{id}` | `revisiones_prioridad` |
| (auxiliar) eventos rechazados | ambos | `mesatech.eventos-rechazados` | la original | — |

## Qué se agregó (mismo patrón que el profesor)

```
Controller -> Service (guarda en RDS) -> *Producer: kafkaTemplate.send(topico, key, json)
                                              |
                                           Kafka (3 particiones)
                                              |
@KafkaListener (@Valid @Payload DTO, @Header particion/offset/key) -> *Service (regla) -> Repository (RDS)
```

Por servicio:
- `kafka/*Producer.java` – envía el evento después de guardar y registra `KAFKA_ENVIO ... CONFIRMADO|FALLIDO`.
- `kafka/*Consumer.java` – `@KafkaListener` igual al `VentaConsumer` del profesor, con `@Valid` y `concurrency`.
- `dto/*Evento.java` – contrato JSON con anotaciones de validación.
- `model/` + `repository/` – tabla donde queda la decisión (con `eventId` único, partición y offset).
- `service/SeguimientoService.java` / `service/RevisionPrioridadService.java` – las reglas de negocio.
- `config/KafkaConfig.java` – conversión JSON→DTO, activación de `@Valid` y manejo de errores
  (2 reintentos de 1 s para fallos transitorios; datos inválidos → `mesatech.eventos-rechazados` con campo y motivo en el log).
- Cambios mínimos en `SolicitudService` y `CategoriaService`: guardar el valor anterior y llamar al productor.

## Cómo probarlo en local (Windows con Git Bash, o Linux)

Requisitos: Docker Desktop, Java 17.

```bash
# 1) Kafka + ZooKeeper + Kafka UI (UI en http://localhost:8090)
docker compose -f kafka/docker-compose.yml up -d
bash kafka/crear-topicos.sh                 # crea los 4 tópicos con 3 particiones y los describe

# 2) MySQL x2 (simulan los RDS) + RabbitMQ
cp entorno-local/.env.example entorno-local/.env   # poner claves locales
docker compose -f entorno-local/docker-compose.yml --env-file entorno-local/.env up -d

# 3) Microservicios (cada uno en su terminal)
bash entorno-local/iniciar-servicio.sh catalogo      # :8082
bash entorno-local/iniciar-servicio.sh solicitudes   # :8081
```

Prueba rápida de los 3 flujos (directo a los servicios; en AWS se hace por React → API Gateway → BFF):

```bash
curl -X POST localhost:8082/v1/catalogo/categorias -H 'Content-Type: application/json' -d '{"nombre":"Redes","descripcion":"VPN","prioridad":"ALTA"}'
curl localhost:8081/v1/solicitudes/categorias                       # llegó por RabbitMQ
curl -X POST localhost:8081/v1/solicitudes -H 'Content-Type: application/json' -d '{"titulo":"VPN","descripcion":"x","prioridad":"ALTA","categoriaId":1}'
curl -X PUT "localhost:8081/v1/solicitudes/1/estado?nuevoEstado=ASIGNADA"
curl -X PUT localhost:8082/v1/catalogo/categorias/1 -H 'Content-Type: application/json' -d '{"nombre":"Redes","descripcion":"VPN","prioridad":" alta "}'
grep KAFKA_ logs/*.log
```

Pruebas de validación (inválido y luego válido con la misma key):

```bash
bash kafka/publicar-json.sh solicitudes.creadas solicitud-9001 pruebas/solicitud-creada-invalido.json
bash kafka/publicar-json.sh solicitudes.creadas solicitud-9001 pruebas/solicitud-creada-valido.json
bash kafka/publicar-json.sh solicitudes.estado-cambiado solicitud-9001 pruebas/estado-cambiado-invalido.json
bash kafka/publicar-json.sh solicitudes.estado-cambiado solicitud-9001 pruebas/estado-cambiado-valido.json
bash kafka/publicar-json.sh catalogo.prioridad-cambiada categoria-501 pruebas/prioridad-cambiada-invalido.json
bash kafka/publicar-json.sh catalogo.prioridad-cambiada categoria-501 pruebas/prioridad-cambiada-valido.json
```

Prueba de consumer lag (concurrencia 1 vs 3):

```bash
KAFKA_CONCURRENCIA=1 KAFKA_RETARDO_MS=50 bash entorno-local/iniciar-servicio.sh solicitudes
bash kafka/medir-lag.sh solicitudes-atencion-group solicitudes.creadas &   # mide cada ~4 s
bash kafka/lote-carga.sh 600                                              # 600 eventos, mismas 30 keys
# repetir con KAFKA_CONCURRENCIA=3
```

Buscar un evento por eventId (reconstruir un caso): `grep <eventId> logs/*.log`

## Despliegue en AWS (EC2 / RDS)

- **EC2 Kafka**: copiar `kafka/docker-compose.yml`, cambiar `localhost:9092` por la IP de la EC2 en
  `KAFKA_ADVERTISED_LISTENERS` (como indica la guía del profesor), `docker compose up -d` y `bash crear-topicos.sh`.
  Abrir el puerto 9092 en el Security Group solo para las EC2 de Catálogo y Solicitudes.
- **EC2 Catálogo / EC2 Solicitudes**: además de las variables de la EP2, definir
  `KAFKA_BOOTSTRAP_SERVERS=<ip-ec2-kafka>:9092` y **`SPRING_DATASOURCE_PASSWORD`** (ya no hay contraseña por defecto en el código).
- `entorno-local/` es solo para pruebas locales; en AWS se usan los RDS y el RabbitMQ reales.

Evidencias de una ejecución real: carpeta `evidencias/` (incluye `operacion.log`). Base del informe: `INFORME-BASE.md`.
