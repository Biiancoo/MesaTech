# 📘 GUÍA MAESTRA DE ESTUDIO · MESATECH CLOUD (EP2)
### Material de Estudio para el Equipo (Kristopher, Bianco, Cesar)
**Asignatura:** Desarrollo Cloud Native I (DSY1107)  
**Evaluación:** Evaluación Parcial 2 (EP2)  

---

## 💡 1. El Resumen de 60 Segundos (Para romper el hielo)
> *"Profesor, en esta segunda unidad evolucionamos **MesaTech Cloud** hacia una arquitectura orientada a eventos (*Event-Driven Architecture*) con persistencia totalmente desacoplada (*Database-per-Service*).  
> Separamos el sistema en **tres instancias EC2 diferentes**: una para el servicio de Catálogo, otra para el servicio de Solicitudes y una tercera para un broker de mensajería RabbitMQ instalado desde cero con Docker Compose.  
> Además, reemplazamos la base de datos única por **dos instancias de Amazon RDS MySQL 100% independientes**. Cuando un administrador crea una categoría, Catálogo la guarda en su RDS y publica un evento asíncrono en RabbitMQ. Solicitudes consume ese evento y guarda una copia local en su propio RDS para usarla al crear tickets de soporte, logrando que ambos servicios funcionen sin consultarse directamente ni acoplarse."*

---

## 🛢️ 2. EL TEMA DE LAS BASES DE DATOS (Estudiar con atención)

Esta es la pregunta fija del profesor: **¿Dónde están las bases de datos y cómo las implementaron?**

### ¿Dónde están?
* **NO están dentro de las máquinas virtuales EC2.**
* **NO están en un contenedor Docker.**
* **Están en Amazon RDS (Relational Database Service)**, que es el servicio gestionado de bases de datos relacionales en la nube de AWS (región `us-east-1` Norte de Virginia).

### ¿Cuáles son las dos instancias y para qué sirve cada una?
Por exigencia de la pauta (*Database-per-Service*), creamos **dos instancias RDS separadas**:

| Instancia RDS en AWS | Motor | Base de Datos (Schema) | Tablas Principales | Microservicio Propietario |
| :--- | :---: | :---: | :---: | :---: |
| **`ventas-seccion-1`** | MySQL 8.0 | `mesatech_catalogo` | `categorias` | **`catalogo-service`** (EC2 A) |
| **`pedidos-seccion-1`** | MySQL 8.0 | `mesatech_solicitudes` | `solicitudes`<br/>`categorias_locales` | **`solicitudes-service`** (EC2 B) |

* **Endpoint RDS Catálogo:** `ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306`
* **Endpoint RDS Solicitudes:** `pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306`
* **Credenciales Maestras:** Usuario `admin`, Contraseña `Monikako2!`

---

### ¿Cómo se implementaron y cómo se conectan? (Paso a Paso)

1. **Aprovisionamiento en AWS:**
   * Se crearon dos bases de datos tipo *MySQL Community* en Amazon RDS.
   * Se configuraron dentro de la misma VPC de las EC2, pero **sin acceso público a Internet**.
   * Sus **Security Groups** tienen una regla de entrada (*Inbound Rule*) en el **puerto TCP 3306** que autoriza únicamente el tráfico originado desde las EC2 del proyecto.

2. **Conexión desde el Código (Spring Boot):**
   * En `application.properties` (o vía variables de entorno al arrancar el `.jar`), cada microservicio tiene configurada la URL de conexión JDBC hacia su propio RDS:
     ```properties
     # En catalogo-service (EC2 A):
     spring.datasource.url=jdbc:mysql://ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/mesatech_catalogo
     spring.datasource.username=admin
     spring.datasource.password=Monikako2!
     spring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver

     # En solicitudes-service (EC2 B):
     spring.datasource.url=jdbc:mysql://pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/mesatech_solicitudes
     spring.datasource.username=admin
     spring.datasource.password=Monikako2!
     spring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver
     ```

3. **Creación de Tablas con Hibernate JPA:**
   * Usamos la propiedad `spring.jpa.hibernate.ddl-auto=update`.
   * Cuando el microservicio arranca en la EC2, Hibernate lee las clases Java con anotación `@Entity` (como `Categoria` o `Solicitud`) y crea o actualiza automáticamente las tablas en la base de datos de AWS sin que tengamos que escribir sentencias SQL manuales.
   * **Detalle clave en `CategoriaLocal`:** En el microservicio de Solicitudes, la tabla `categorias_locales` define `@Id private Long categoriaId;` **sin autoincremento** (`@GeneratedValue`), porque debe almacenar exactamente el mismo ID que viene desde el Catálogo.

4. **Regla de Oro que el profesor evaluará:**
   * **Aislamiento total:** `catalogo-service` jamás conoce el endpoint ni tiene credenciales de `RDS Solicitudes`. Y `solicitudes-service` jamás se conecta a `RDS Catálogo`. No hay lecturas cruzadas de SQL.

---

## 🐇 3. EL BROKER DE MENSAJERÍA (RabbitMQ con Docker Compose)

### ¿Dónde está y cómo se levantó?
* Está en la **EC2 C** (Ubuntu 24.04 LTS, IP privada `172.31.44.204`).
* Se instaló **Docker Engine** y el plugin **Docker Compose**.
* El contenedor corre la imagen oficial `rabbitmq:3.13-management`.

### Componentes de RabbitMQ que deben saberse de memoria:
1. **Virtual Host:** `mesatech` *(Aísla los recursos de mensajería del proyecto)*.
2. **Exchange:** `catalogo.exchange` *(Tipo `direct`, `durable: true`. Recibe los eventos del publicador)*.
3. **Cola (Queue):** `solicitudes.catalogo.queue` *(`durable: true`, `auto_delete: false`. Almacena los mensajes hasta que el consumidor los lea)*.
4. **Routing Key:** `categoria.creada` *(La etiqueta que une el exchange con la cola)*.
5. **Usuarios creados:**
   * `catalogo_publicador` (contraseña `catalogo123`): Solo publica en `mesatech`.
   * `solicitudes_consumidor` (contraseña `solicitudes123`): Solo consume de `mesatech`.
   * `admin` (contraseña `admin123`): Administrador de la interfaz web.
6. **Puertos:**
   * **`5672`:** Protocolo AMQP (tráfico rápido de las aplicaciones por red privada).
   * **`15672`:** Panel Web de Gestión (HTTP para ver las colas en el navegador).
7. **Volumen persistente:** `rabbitmq_data:/var/lib/rabbitmq` *(Garantiza que si el contenedor se apaga o se reinicia, las colas y los mensajes no se borren)*.

---

## 🔄 4. EL VIAJE DE UNA CATEGORÍA (Flujo paso a paso)

Si el profesor pregunta: *"Explíquenme qué pasa cuando se crea una categoría"*:

1. **Creación:** Un Administrador autenticado en React (con Microsoft Entra ID) llena el formulario y envía un `POST /v1/catalogo/categorias`.
2. **Persistencia 1:** La petición llega a `catalogo-service` (EC2 A). Este valida los datos y guarda la categoría en **RDS Catálogo**.
3. **Publicación:** Inmediatamente después, `catalogo-service` genera un evento JSON:
   ```json
   {
     "eventId": "uuid-generado",
     "tipoEvento": "CATEGORIA_CREADA",
     "fechaEvento": "2026-11-02T10:00:00",
     "categoriaId": 1,
     "nombre": "Hardware",
     "descripcion": "Problemas de mouse y teclado",
     "prioridad": "MEDIA"
   }
   ```
   Lo envía a RabbitMQ con modo de entrega persistente (`MessageDeliveryMode.PERSISTENT`) y espera la confirmación (**Publisher Confirm ACK**).
4. **Enrutamiento:** RabbitMQ recibe el mensaje en `catalogo.exchange`, mira la routing key `categoria.creada` y lo deposita en la cola `solicitudes.catalogo.queue`.
5. **Consumo:** `solicitudes-service` (EC2 B) tiene un listener `@RabbitListener` escuchando esa cola. En cuanto entra el mensaje, lo lee y lo guarda en su tabla local `categorias_locales` de **RDS Solicitudes**.
6. **Acknowledge (ACK):** Solo cuando la base de datos de Solicitudes confirmó el guardado exitoso, Spring AMQP le avisa a RabbitMQ: *"Listo, mensaje procesado, ya puedes sacarlo de la cola"*.
7. **Uso en Solicitudes:** Cuando un usuario crea un ticket de soporte, `solicitudes-service` verifica que la categoría exista en su base de datos local y crea la solicitud.

---

## 🧪 5. LAS 8 PRUEBAS OBLIGATORIAS (P1 a P8)

| Prueba | Qué hacemos en vivo | Qué se ve en pantalla |
| :--- | :--- | :--- |
| **P1: Separación Real** | Mostramos los comandos `hostname` e `ip addr` en las terminales y los endpoints en AWS. | Se demuestra que son 3 EC2 distintas y 2 endpoints RDS diferentes. No hay nada compartido. |
| **P2: Flujo Completo** | Creamos una categoría desde la app. | Se ve el log en Catálogo (EC2 A), la categoría en RDS 1, el log en Solicitudes (EC2 B) y la categoría en RDS 2. |
| **P3: Consumidor Detenido** | Apagamos el consumidor en EC2 B (`kill <PID>`) y creamos una categoría. | La categoría se guarda en RDS 1. En la web de RabbitMQ la cola muestra **Ready: 1**. En RDS 2 no existe aún. |
| **P4: Consumo Diferido** | Volvemos a prender el consumidor en EC2 B. | Lee el mensaje pendiente, lo guarda en RDS 2 y la cola de RabbitMQ vuelve a **Ready: 0**. |
| **P5: Reinicio de Broker** | Con consumidor apagado, enviamos un mensaje (Ready: 1). En EC2 C corremos `docker compose down` y `docker compose up -d`. | El broker se apaga y vuelve a subir. El mensaje sigue ahí intacto gracias al volumen `rabbitmq_data`. |
| **P6: Reinicio de Servicios** | Reiniciamos `catalogo-service` y `solicitudes-service`. | Al consultar de nuevo, no se ha perdido ni un solo dato de las dos bases de datos RDS. |
| **P7: Fallo de Publicación** | Apagamos RabbitMQ (`docker compose stop`) e intentamos crear una categoría. | La app responde con error controlado `503 Service Unavailable` explicando que RabbitMQ no respondió, pero la categoría sí quedó en RDS 1. |
| **P8: Continuidad EP1** | Probamos entrar sin login (`401`), cambiar de CREADA a RESUELTA (`409 Conflict`) y consultar `/v2/solicitudes`. | Se demuestra que todas las reglas de la EP1 siguen vivas. |

---

## 🎓 6. RESPUESTAS TÉCNICAS A PREGUNTAS SORPRESA (Criterio C9 - 10 Puntos)

1. **¿Qué diferencia hay entre una cola durable y un mensaje persistente?**
   * *La cola durable guarda la estructura de la cola tras un reinicio. El mensaje persistente (`delivery_mode=2`) guarda el contenido en disco. Si la cola es durable pero el mensaje no es persistente, tras reiniciar el broker la cola estará vacía.*
2. **¿Por qué el sistema no garantiza Exactly-Once?**
   * *Porque en redes distribuidas pueden ocurrir cortes justo antes de que el consumidor envíe el ACK. RabbitMQ reentregará el mensaje para no perderlo (*At-Least-Once*). Por eso el consumidor debe ser idempotente (usar el `categoriaId` como PK para no duplicar).*
3. **¿Cómo resolverían en producción que la BD se guarde pero RabbitMQ falle (Prueba P7)?**
   * *Implementando el patrón **Transactional Outbox**: la categoría y el evento se guardan en la misma transacción de la base de datos local en una tabla de eventos pendientes, y un proceso en segundo plano se encarga de reintentar la publicación a RabbitMQ hasta que tenga éxito.*
