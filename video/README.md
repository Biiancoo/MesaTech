# Video explicativo del código (EP3)

`MesaTech-EP3-explicacion-codigo.mp4`: 14 minutos, 1080p, narrado en español, con el código real de Kafka, RabbitMQ, BFF, React y Terraform.
Subtítulos: `MesaTech-EP3-explicacion-codigo.srt` (en VLC se cargan solos si están en la misma carpeta).

## Capítulos

```
00:00  MesaTech Cloud · Evaluación 3
00:23  Qué pide el profe
01:04  Arquitectura (la del profe)
01:39  Recorrido de un evento: crear una solicitud
02:15  Dependencia y configuración
02:52  SolicitudService: la operación real origina el evento
03:16  SolicitudEventoProducer
03:47  El contrato: SolicitudCreadaEvento
04:23  SolicitudCreadaConsumer (patrón del profe)
04:55  SeguimientoService: las reglas 1 y 2
05:27  Persistencia: tabla por regla en el RDS propio
05:54  KafkaConfig (1): JSON → DTO y validación
06:24  KafkaConfig (2): reintentos y tópico de rechazos
06:56  Catálogo: el cambio de prioridad
07:19  RevisionPrioridadService: la regla 3
07:42  Los 6 JSON de prueba
08:11  Logs operativos y búsqueda por eventId
08:39  Particiones y consumer groups
09:08  Consumer lag: concurrencia 1 vs 3
09:43  Continuidad EP2: RabbitMQ intacto
10:13  Frontend React: de la pantalla al evento
10:37  BFF: la puerta segura
11:06  Terraform: toda la arquitectura en código
11:34  ec2.tf: un microservicio
12:01  scripts/microservicio.sh: el arranque de cada EC2
12:30  Red, seguridad y API Gateway
13:00  Scripts para la presentación (terraform/ops)
13:30  El día de la presentación
```
