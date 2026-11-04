# INFORME TÉCNICO · EVALUACIÓN PARCIAL 2 (EP2)
## MesaTech Cloud: Arquitectura Cloud-Native con Mensajería Asíncrona y Persistencia Independiente

**Asignatura:** DSY1107 - Desarrollo Cloud Native I  
**Equipo:**
* Kristopher Astudillo
* Bianco Martínez
* Cesar Flores  

**Fecha:** Noviembre 2026  
**Repositorio Oficial:** `https://github.com/KrisAndre-25/MesaTech-Cloud` (Rama: `feature/ep2-rabbitmq`)

---

## 1. Introducción y Evolución respecto a la EP1

La presente solución representa la evolución arquitectónica de **MesaTech Cloud**, una plataforma de soporte técnico (*Help Desk*) diseñada bajo los principios y patrones fundamentales de computación Cloud-Native.

### 1.1 Cambios Clave respecto a la EP1
1. **Desacoplamiento Total de Persistencia (Database-per-Service):**
   * En la EP1 se utilizaba una base de datos PostgreSQL compartida (o en contenedor local).
   * En la EP2 se eliminó cualquier acoplamiento a nivel de datos. Se desplegaron **dos instancias Amazon RDS MySQL completamente independientes y exclusivas**:
     * `RDS Catálogo`: Aloja exclusivamente las categorías y prioridades maestras.
     * `RDS Solicitudes`: Aloja las solicitudes de soporte y una réplica local sincronizada de las categorías de atención.
2. **Despliegue Multi-Instancia en Cómputo EC2:**
   * En la EP1 los servicios podían coexistir en una misma máquina virtual.
   * En la EP2 se distribuyen en **tres instancias Amazon EC2 diferenciadas** dentro de la VPC:
     * `EC2 A`: Microservicio `catalogo-service` (Spring Boot 4.1.1 / Java 17).
     * `EC2 B`: Microservicio `solicitudes-service` (Spring Boot 4.1.1 / Java 17).
     * `EC2 C`: Broker de mensajería `RabbitMQ` desplegado con Docker Engine y Docker Compose sobre Ubuntu 24.04 LTS.
     * `BFF Service`: Mantiene la seguridad perimetral, integración con Entra ID y ruteo, alojado en la instancia EC2 designada.
3. **Comunicación Asíncrona Orientada a Eventos:**
   * Se erradicó cualquier consulta HTTP sincrónica o lectura cruzada de SQL entre Catálogo y Solicitudes.
   * La propagación de nuevas categorías se realiza mediante eventos asíncronos en RabbitMQ con persistencia de mensajes (`MessageDeliveryMode.PERSISTENT`), confirmaciones de publicación (*Publisher Confirms*) y confirmación de consumo tras persistir en base de datos (*Acknowledge Mode AUTO*).

---

## 2. Diagrama Real de Despliegue y Arquitectura

![Diagrama Oficial de Arquitectura MesaTech Cloud](Diagrama%20sin%20título.drawio.png)
*Figura 1: Topología de arquitectura en AWS con React, Entra ID, API Gateway, BFF, 3 instancias EC2, RabbitMQ y 2 instancias Amazon RDS independientes.*

```mermaid
flowchart TD
    subgraph Client["Cliente y Seguridad Federada"]
        U["👤 Usuario (Admin / Operador / Cliente)"]
        SPA["⚛️ SPA React 19 + MSAL"]
        Entra["🔐 Microsoft Entra ID (OAuth2 / OIDC)"]
    end

    subgraph AWS_Cloud["Amazon Web Services (AWS VPC us-east-1)"]
        GW["☁️ AWS API Gateway (HTTP API + JWT Authorizer)"]

        subgraph EC2_Host["Cómputo en Instancias EC2"]
            BFF["🚪 BFF Service (Spring Boot :8080)<br/>Resource Server JWT + RBAC"]
            
            subgraph EC2_A["EC2 A: Catálogo (Publicador)"]
                CAT["🗂️ catalogo-service (:8082)<br/>Spring Boot"]
            end

            subgraph EC2_B["EC2 B: Solicitudes (Consumidor)"]
                SOL["🎫 solicitudes-service (:8081)<br/>Spring Boot"]
            end

            subgraph EC2_C["EC2 C: Broker de Mensajería"]
                RABBIT["🐇 RabbitMQ 3.13 (Docker Compose)<br/>vhost: mesatech<br/>Exchange: catalogo.exchange<br/>Cola: solicitudes.catalogo.queue"]
            end
        end

        subgraph RDS_Tier["Persistencia Relacional Exclusiva"]
            RDS_CAT[("🛢️ Amazon RDS MySQL 1<br/>Instancia: ventas-seccion-1<br/>DB: mesatech_catalogo<br/>Tabla: categorias")]
            RDS_SOL[("🛢️ Amazon RDS MySQL 2<br/>Instancia: pedidos-seccion-1<br/>DB: mesatech_solicitudes<br/>Tablas: solicitudes, categorias_locales")]
        end
    end

    %% Flujos de Autenticacion y Acceso
    U --> SPA
    SPA -- "1. Login / Obtener Token" --> Entra
    Entra -. "JWT con roles" .-> SPA
    SPA -- "2. Solicitudes con Bearer Token" --> GW
    GW --> BFF
    BFF -. "Valida firma, issuer y audience" .-> Entra

    %% Flujos de Negocio y Persistencia
    BFF -- "HTTP /v1/catalogo" --> CAT
    BFF -- "HTTP /v1/solicitudes" --> SOL

    CAT -- "Escritura directa" --> RDS_CAT
    SOL -- "Escritura y lectura local" --> RDS_SOL

    %% Flujo de Mensajería Asíncrona
    CAT -- "Publica evento: categoria.creada (AMQP :5672)" --> RABBIT
    RABBIT -- "Consume evento y persiste réplica local" --> SOL
```

---

## 3. Inventario de Infraestructura y Componentes

### 3.1 Instancias Amazon EC2
| Nombre Lógico | Componente Desplegado | SO / Runtime | IP Privada | IP Pública / DNS |
| :--- | :--- | :--- | :--- | :--- |
| **EC2 C** | Broker RabbitMQ 3.13 (Docker Engine + Compose) | Ubuntu 24.04 LTS | `172.31.44.204` | Variable AWS (`54.205.28.82`) |
| **EC2 A** | `catalogo-service` (Publicador) | Ubuntu 24.04 / OpenJDK 17 | `172.31.39.222` | Variable AWS (`34.229.180.144`) |
| **EC2 B** | `solicitudes-service` (Consumidor) | Ubuntu 24.04 / OpenJDK 17 | `172.31.36.195` | Variable AWS (`52.202.211.136`) |
| **EC2 BFF/Web**| `bff-service` + Servidor Web React | Ubuntu 24.04 / OpenJDK 17 | Compartida | Expuesta vía API Gateway |

### 3.2 Instancias Amazon RDS (Bases de Datos Independientes)
| Identificador RDS | Motor / Versión | Base de Datos | Usuario | Endpoint de Conexión |
| :--- | :--- | :--- | :--- | :--- |
| **`ventas-seccion-1`** | MySQL Community 8.0 | `mesatech_catalogo` | `admin` | `ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306` |
| **`pedidos-seccion-1`** | MySQL Community 8.0 | `mesatech_solicitudes` | `admin` | `pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306` |

---

## 4. Matriz de Comunicaciones y Seguridad de Red

| Destino | Puerto TCP | Origen Autorizado | Propósito y Justificación |
| :--- | :---: | :--- | :--- |
| **EC2 RabbitMQ** | `5672` | Security Group de EC2 A y EC2 B (Red Privada VPC) | Tráfico de mensajería AMQP sin cifrar dentro del perímetro privado seguro de la VPC. Bloqueado a Internet. |
| **EC2 RabbitMQ** | `15672` | IP Administrativa /32 | Interfaz Web de Gestión y monitoreo de colas/exchanges. |
| **RDS Catálogo** | `3306` | Security Group exclusivo de EC2 A | Consultas y persistencia de `catalogo-service`. Sin acceso público directo. |
| **RDS Solicitudes**| `3306` | Security Group exclusivo de EC2 B | Consultas y persistencia de `solicitudes-service`. Sin acceso público directo. |
| **EC2 Administradas**| `22` | IP Administrativa /32 | Conexión SSH para despliegue y administración de contenedores y servicios. |
| **BFF Service** | `8080` | AWS API Gateway | Recepción de llamadas enrutadas tras validación de JWT Authorizer. |

---

## 5. Despliegue de RabbitMQ desde Cero con Docker Compose

En la instancia **EC2 C** (Ubuntu 24.04 LTS), se configuró el entorno desde cero siguiendo el estándar oficial de Docker:

### 5.1 Archivo `compose.yaml`
```yaml
services:
  rabbitmq:
    image: rabbitmq:3.13-management
    container_name: rabbitmq
    hostname: rabbitmq-broker
    restart: always
    ports:
      - "5672:5672"
      - "15672:15672"
    environment:
      RABBITMQ_DEFAULT_USER: ${RABBITMQ_DEFAULT_USER:-admin}
      RABBITMQ_DEFAULT_PASS: ${RABBITMQ_DEFAULT_PASS:-admin123}
    volumes:
      - rabbitmq_data:/var/lib/rabbitmq

volumes:
  rabbitmq_data:
```

### 5.2 Justificación de Parámetros Técnicos
* **`image: rabbitmq:3.13-management`**: Imagen oficial con versión fijada explícitamente para garantizar reproducibilidad e incluir el plugin de administración web.
* **`hostname: rabbitmq-broker`**: Esencial para que el nodo de Erlang mantenga el nombre del almacenamiento interno de RabbitMQ (`/var/lib/rabbitmq/mnesia/rabbit@rabbitmq-broker`), evitando pérdida de metadatos o colas al recrear el contenedor.
* **`volumes: rabbitmq_data:/var/lib/rabbitmq`**: Volumen persistente administrado por Docker que preserva definiciones, índices de mensajes y colas durables tras reinicios y recreaciones de contenedores.
* **`restart: always`**: Asegura que el servicio se levante automáticamente ante fallos imprevistos o reinicios de la máquina virtual EC2.

### 5.3 Recursos de Mensajería Creados
* **Virtual Host:** `mesatech`
* **Exchange:** `catalogo.exchange` (Tipo: `direct`, `durable: true`)
* **Cola:** `solicitudes.catalogo.queue` (`durable: true`, `auto_delete: false`)
* **Routing Key:** `categoria.creada`
* **Usuarios:**
  * `catalogo_publicador`: Usuario exclusivo para publicar eventos desde EC2 A.
  * `solicitudes_consumidor`: Usuario exclusivo para consumir la cola desde EC2 B.

---

## 6. Contrato del Evento y Flujo Asíncrono

### 6.1 Contrato del Mensaje JSON
Al persistirse una nueva categoría en Catálogo, se publica un mensaje JSON estandarizado:
```json
{
  "eventId": "a7b8c9d0-1234-5678-9abc-def012345678",
  "tipoEvento": "CATEGORIA_CREADA",
  "fechaEvento": "2026-11-02T10:15:30.123",
  "categoriaId": 4,
  "nombre": "Redes y Conectividad",
  "descripcion": "Incidencias relacionadas con switches, routers y VPN",
  "prioridad": "ALTA"
}
```

### 6.2 Garantía del Identificador
El campo `categoriaId` conserva la clave primaria generada en el catálogo original (`mesatech_catalogo.categorias`). En el microservicio consumidor (`solicitudes-service`), la entidad local `CategoriaLocal` define:
```java
@Id
@Column(name = "categoria_id", nullable = false)
private Long categoriaId; // Sin @GeneratedValue: mantiene fidelidad de origen
```

---

## 7. Ejecución y Evidencia de Pruebas Obligatorias (P1 a P8)

### P1: Separación Real de Instancias y Bases de Datos
* **Procedimiento:** Ejecución de `hostname`, `ip addr` y comprobación de endpoints RDS en ambas EC2.
* **Resultado:**
  * EC2 A (`172.31.39.222`) ejecuta `catalogo-service` y apunta exclusivamente al endpoint `ventas-seccion-1...`.
  * EC2 B (`172.31.36.195`) ejecuta `solicitudes-service` y apunta exclusivamente a `pedidos-seccion-1...`.
  * No existen conexiones SQL cruzadas entre ambas instancias.

### P2: Flujo Completo de Creación, Publicación y Consumo
* **Procedimiento:** Crear categoría desde la SPA o vía `POST /v1/catalogo/categorias` con token de administrador.
* **Resultado:**
  1. La categoría se almacena en la tabla `categorias` de RDS Catálogo.
  2. `catalogo-service` recibe la confirmación ACK de RabbitMQ.
  3. `solicitudes-service` recibe el mensaje en su listener y lo inserta en `categorias_locales` de RDS Solicitudes.
  4. Se crea exitosamente una solicitud referenciando el `categoriaId` recibido.

### P3: Prueba con Consumidor Detenido
* **Procedimiento:** Se detiene el proceso de `solicitudes-service` en EC2 B (`systemctl stop solicitudes` o `kill <PID>`). Luego, se registra una categoría nueva ("Soporte Cloud") en Catálogo.
* **Resultado:**
  * La categoría se guarda en RDS Catálogo.
  * En la consola de RabbitMQ (`http://<IP-EC2-C>:15672`), la cola `solicitudes.catalogo.queue` muestra **Messages Ready: 1**, **Unacked: 0**.
  * En RDS Solicitudes, la tabla `categorias_locales` NO contiene aún el nuevo registro.

### P4: Consumo Diferido y Vaciado de Cola
* **Procedimiento:** Se reinicia `solicitudes-service` en EC2 B.
* **Resultado:**
  * Al iniciar, Spring AMQP detecta el mensaje pendiente en `solicitudes.catalogo.queue`.
  * El listener procesa el JSON y escribe la categoría en `categorias_locales` de RDS Solicitudes.
  * La cola pasa inmediatamente a **Messages Ready: 0**, **Unacked: 0**.

### P5: Reinicio del Broker RabbitMQ con Conservación de Volumen
* **Procedimiento:** Con el consumidor detenido, se publica una categoría nueva (mensaje pendiente Ready: 1). En EC2 C se ejecutan los comandos `docker compose down` y `docker compose up -d` (sin flags `-v`).
* **Resultado:**
  * El contenedor se recrea. Gracias al volumen `rabbitmq_data` y al `hostname` estático, el virtual host `mesatech`, el exchange, la cola durable y el mensaje persistente sobreviven intactos.
  * Al arrancar el consumidor, el mensaje pendiente se procesa y se almacena en RDS Solicitudes.

### P6: Reinicio de Aplicaciones y Persistencia
* **Procedimiento:** Se reinician ambos microservicios Java (`catalogo-service` y `solicitudes-service`).
* **Resultado:**
  * Tras el reinicio, se consultan `GET /v1/catalogo/categorias` y `GET /v1/solicitudes/categorias`.
  * Todos los registros históricos persisten sin pérdida alguna en sus respectivas instancias RDS.

### P7: Fallo de Publicación en RabbitMQ
* **Procedimiento:** Se detiene el contenedor de RabbitMQ (`docker compose stop rabbitmq`) y se intenta crear una categoría mediante `POST /v1/catalogo/categorias`.
* **Resultado:**
  * El microservicio detecta el timeout/rechazo en la publicación y responde de forma controlada con código HTTP 503 Service Unavailable:
    `{"error": "Error al publicar evento en RabbitMQ", "categoriaId": 7, "advertencia": "La categoría fue guardada en RDS Catálogo, pero la publicación en RabbitMQ no pudo ser confirmada."}`
  * Al consultar RDS Catálogo, el registro ID 7 existe. En RDS Solicitudes, la categoría no existe.
  * **Explicación técnica:** Ilustra el desacoplamiento de la transacción local frente a la transacción distribuida. No se utiliza 2PC (Two-Phase Commit) para no penalizar la disponibilidad; en un entorno de alta resiliencia empresarial esto se resolvería con el patrón *Transactional Outbox*.

### P8: Continuidad con la EP1
* **Procedimiento:** Se ejecutan las validaciones de seguridad de la EP1:
  * Petición sin token -> `401 Unauthorized`.
  * Cliente intentando crear categorías -> `403 Forbidden`.
  * Intento de pasar una solicitud de `CREADA` a `RESUELTA` directamente -> `409 Conflict` (máquina de estados exige pasar por `EN_PROCESO`).
  * Endpoint `/v2/solicitudes` entrega las solicitudes con la categoría enriquecida.

---

## 8. Reflexión Técnica: Publicación, Persistencia y Límites

1. **Diferencia entre Cola Durable y Mensaje Persistente:**
   * Una **cola durable** (`durable: true`) garantiza que los metadatos y la estructura de la cola sobrevivirán a un reinicio del broker.
   * Sin embargo, si los mensajes enviados a ella no se marcan con modo de entrega persistente (`MessageDeliveryMode.PERSISTENT`), RabbitMQ los mantendrá únicamente en memoria RAM y se perderán tras un reinicio. Ambos mecanismos son complementarios e indispensables.
2. **Semántica de Entrega At-Least-Once vs Exactly-Once:**
   * En sistemas distribuidos desacoplados con confirmaciones (ACKs), la semántica ofrecida es **At-Least-Once** (al menos una vez). Si el consumidor procesa el mensaje y escribe en la base de datos, pero la red falla justo antes de enviar el ACK al broker, RabbitMQ reentregará el mensaje al volver a conectar.
   * Por ello, el consumidor debe implementar idempotencia en el negocio (por ejemplo, mediante la clave primaria fija `categoriaId` que ejecuta un `save()` / `UPSERT` en lugar de autogenerar duplicados).

---

## 9. Conclusión

La arquitectura implementada en **MesaTech Cloud EP2** cumple cabalmente con todos los requerimientos de la pauta de evaluación: desacoplamiento efectivo a nivel de cómputo (3 EC2) y de persistencia (2 RDS independientes), aislamiento seguro de red, persistencia robusta ante fallos de componentes, y continuidad operativa con el estándar de seguridad y reglas de negocio heredadas de la EP1.
