# GUÍA MAESTRA DE DEFENSA EN VIVO (15 MINUTOS)
## Evaluación Parcial 2 (EP2) · MesaTech Cloud

---

## ⏰ Cronograma Sugerido de los 15 Minutos

| Minuto | Actividad | Quién / Qué Mostrar |
| :---: | :--- | :--- |
| **00:00 - 02:00** | **Introducción y Arquitectura (C1, C2)** | Mostrar el diagrama de arquitectura y las consolas de AWS: 3 EC2 activas y 2 instancias RDS independientes. |
| **02:00 - 04:00** | **Infraestructura de RabbitMQ (C3, C4, C5)** | Mostrar terminal de EC2 C con `docker compose ps` y panel web en puerto `:15672` (vhost `mesatech`, exchange `catalogo.exchange`, cola `solicitudes.catalogo.queue`). |
| **04:00 - 08:00** | **Demostración del Flujo Completo (P2, C6)** | Crear una categoría desde React / Postman -> Ver log de publicación en EC2 A -> Ver cola y log de consumo en EC2 B -> Ver registros en MySQL 1 y MySQL 2 -> Crear solicitud en React. |
| **08:00 - 11:00** | **Prueba de Resiliencia / Consumidor Detenido (P3, P4)** | Detener consumidor en EC2 B -> Publicar categoría -> Mostrar mensaje **Ready: 1** en RabbitMQ -> Reactivar consumidor -> Ver cómo se procesa y la cola queda en 0. |
| **11:00 - 15:00** | **Preguntas Individuales del Profesor (C9)** | Responder preguntas teóricas y técnicas sobre confirmaciones, puertos, seguridad y persistencia. |

---

## 🖥️ Preparación Previa al Inicio del Bloque (Llegar Listos)

Tener abiertas y organizadas las siguientes ventanas en el navegador y terminales:
1. **Pestaña 1:** Interfaz de RabbitMQ Management: `http://<IP-EC2-C>:15672` (Login: `admin` / `admin123` o `guest`).
2. **Pestaña 2:** Consola de AWS Academy mostrando la lista de instancias EC2 y de bases de datos RDS.
3. **Pestaña 3:** Frontend de React / API Gateway de MesaTech.
4. **Terminal 1 (SSH a EC2 A - Catálogo):** `tail -f /var/log/catalogo.log` (o consola de ejecución de Spring Boot).
5. **Terminal 2 (SSH a EC2 B - Solicitudes):** `tail -f /var/log/solicitudes.log` (o consola de ejecución de Spring Boot).
6. **Terminal 3 (SSH a EC2 C - RabbitMQ):** Lista para ejecutar `docker exec rabbitmq rabbitmqctl list_queues -p mesatech`.
7. **Postman / Thunder Client:** Colección con los requests listos:
   * `POST /v1/catalogo/categorias`
   * `GET /v1/catalogo/categorias`
   * `GET /v1/solicitudes/categorias`
   * `POST /v1/solicitudes`

---

## 🎯 Preguntas Típicas del Docente y Respuestas Perfectas (Criterio C9)

### Pregunta 1: ¿Por qué dos esquemas dentro de una misma instancia RDS no cumplen la separación solicitada?
> **Respuesta del estudiante:**  
> *"Porque dos esquemas en una sola instancia RDS comparten los mismos recursos de cómputo (CPU, memoria, IOPS del disco) y el mismo motor de base de datos. Si un microservicio satura el motor o si la instancia se cae, ambos servicios colapsan simultáneamente, violando el principio de aislamiento de fallos (*fault domain*) y la independencia del patrón Database-per-Service. Con dos instancias RDS separadas, cada microservicio es 100% autónomo y tiene credenciales y endpoints exclusivos."*

### Pregunta 2: ¿Cuál es la diferencia entre el puerto 5672 y el 15672 en la EC2 de RabbitMQ?
> **Respuesta del estudiante:**  
> *"El puerto **5672** es el puerto del protocolo **AMQP 0-9-1**, utilizado por los microservicios (`catalogo-service` y `solicitudes-service`) para la publicación y consumo de mensajes en alta velocidad. Por seguridad, está restringido al Security Group de la red privada VPC.  
> El puerto **15672** es el puerto **HTTP** de la interfaz web de gestión (*RabbitMQ Management Plugin*), utilizado exclusivamente por administradores para monitorear colas, exchanges y métricas mediante un navegador web."*

### Pregunta 3: ¿Qué diferencia hay entre una cola durable y la publicación persistente de mensajes?
> **Respuesta del estudiante:**  
> *"Una **cola durable** (`durable: true`) garantiza que los metadatos y la estructura de la cola sobreviven a un reinicio del broker RabbitMQ.  
> Sin embargo, si los mensajes enviados a ella no son marcados como persistentes (`delivery_mode = 2` o `MessageDeliveryMode.PERSISTENT`), RabbitMQ los guarda solo en RAM y se perderán tras reiniciar el servicio.  
> Para que no haya pérdida de datos, **ambos deben ser persistentes**: la cola debe ser durable y el mensaje debe tener modo de entrega persistente."*

### Pregunta 4: ¿Qué son los Publisher Confirms y cómo los implementaron?
> **Respuesta del estudiante:**  
> *"Es una extensión de RabbitMQ que permite al publicador saber con certeza si el broker recibió y persistió el mensaje en disco. Lo configuramos con `spring.rabbitmq.publisher-confirm-type=correlated` y `publisher-returns=true`.  
> En el código (`CategoriaPublisher`), usamos un `CorrelationData` con un UUID y esperamos el `confirm.ack()`. Si el broker responde NACK o expira el tiempo límite, nuestro código lanza una excepción controlada informando que RabbitMQ no confirmó la entrega."*

### Pregunta 5: En el consumidor, ¿cuándo se le envía el ACK a RabbitMQ?
> **Respuesta del estudiante:**  
> *"El ACK se envía **únicamente después** de que la categoría se persistió exitosamente en la base de datos de Solicitudes (`CategoriaLocalRepository.save()`). Usamos el modo de reconocimiento `AUTO` de Spring AMQP: el contenedor de Spring envía el ACK a RabbitMQ solo si el método `@RabbitListener` finaliza sin lanzar excepciones. Si la base de datos falla, la excepción se propaga, no se envía ACK y el mensaje vuelve a la cola para no perder datos."*

### Pregunta 6: ¿Qué ocurre si la base de datos de Catálogo guarda la categoría, pero RabbitMQ falla al publicar (Prueba P7)?
> **Respuesta del estudiante:**  
> *"Ocurre una inconsistencia temporal propia de los sistemas distribuidos sin transacciones distribuidas 2PC. La categoría queda almacenada en el RDS de Catálogo, pero `catalogo-service` captura la falla de RabbitMQ y retorna un código HTTP 503 con un mensaje controlado de advertencia.  
> La persistencia local no se revierte automáticamente porque son sistemas independientes. En una arquitectura de producción avanzada, esto se resuelve implementando el patrón **Transactional Outbox**, donde el evento se guarda en una tabla local de la misma base de datos y un proceso en segundo plano reintenta la publicación hacia RabbitMQ."*

---

## 📋 Comandos Rápidos de Emergencia en la Demostración

### 1. Ver estado del contenedor RabbitMQ (EC2 C)
```bash
docker compose ps
docker exec rabbitmq rabbitmq-diagnostics -q ping
```

### 2. Listar colas y mensajes pendientes (EC2 C)
```bash
docker exec rabbitmq rabbitmqctl list_queues -p mesatech name messages messages_ready messages_unacknowledged
```

### 3. Detener / Iniciar Consumidor para Pruebas P3 y P4 (EC2 B)
```bash
# Para detener el consumidor (P3)
kill -9 $(pgrep -f 'solicitudes-service')

# Para volver a iniciar el consumidor (P4)
java -jar ~/solicitudes-service-0.0.1-SNAPSHOT.jar &
```

### 4. Consultar MySQL desde terminal en las EC2
```bash
# En EC2 A (Catálogo):
mysql -h ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com -u admin -p -e "SELECT * FROM mesatech_catalogo.categorias;"

# En EC2 B (Solicitudes):
mysql -h pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com -u admin -p -e "SELECT * FROM mesatech_solicitudes.categorias_locales;"
```

### 5. Probar creación de categoría con curl (o Postman)
```bash
curl -X POST http://<IP-EC2-A>:8082/v1/catalogo/categorias \
  -H "Content-Type: application/json" \
  -d '{"nombre": "Redes y Servidores", "descripcion": "Fallas de enlace y switches", "prioridad": "ALTA"}'
```
