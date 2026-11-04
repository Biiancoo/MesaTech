# 🪑 MesaTech Cloud · Evaluación Parcial N° 2 (EP2)
### DSY1107 — Desarrollo Cloud Native I · Sección 001V
**Duoc UC — Escuela de Informática y Telecomunicaciones**  
**Docente:** Paulo Andrés Berrios Díaz  
**Integrantes:**
* Kristopher Astudillo
* Bianco Martínez
* Cesar Flores

---

## 📌 1. Estructura del Repositorio

El proyecto se encuentra organizado en módulos independientes para facilitar la navegación y el despliegue desacoplado en Amazon Web Services (AWS):

```
CloudNativeEv2/
├── publicador/              # Microservicio Spring Boot Publicador (Ventas / Catálogo) -> Puerto :8082 / :8080
├── consumidor/              # Microservicio Spring Boot Consumidor (Pedidos / Solicitudes) -> Puerto :8081
├── mesatech-backend/        # Dominio completo MesaTech (catalogo-service, solicitudes-service, bff-service)
├── mesatech-frontend/       # SPA React 19 + MSAL (Microsoft Entra ID)
└── documentacion/           # Entregables oficiales de la evaluación
    ├── INFORME_EP2_MESATECH_CLOUD_ACTUALIZADO.docx     # Informe técnico completo en formato Word
    ├── PRESENTACION_EP2_MESATECH_CLOUD_ACTUALIZADA.pptx # Presentación oficial para defensa (15 min)
    ├── Diagrama sin título.drawio.png                 # Diagrama de topología de arquitectura en AWS
    ├── GUIA_DEFENSA_15MINUTOS_EP2.md                   # Libreto de defensa y preguntas del docente
    └── RESUMEN_EJECUTIVO_Y_GUIA_ESTUDIO_EQUIPO.md      # Resumen conceptual de estudio para el equipo
```

---

## 🏗️ 2. Arquitectura de la Solución (AWS us-east-1)

El sistema opera bajo una **Arquitectura Orientada a Eventos (EDA)** con el patrón **Database-per-Service**:

1. **EC2 A (Publicador):** Microservicio que persiste el registro en su base de datos exclusiva y publica un evento JSON en RabbitMQ con modo persistente y confirmación (*Publisher Confirms*).
2. **EC2 C (Broker RabbitMQ):** Servidor RabbitMQ 3.13 desplegado con Docker Compose sobre Ubuntu 24.04 LTS. Maneja el Virtual Host, Exchange Direct y Colas Durables con volumen persistente en disco.
3. **EC2 B (Consumidor):** Microservicio que escucha la cola de RabbitMQ, consume el mensaje y guarda una réplica en su propia base de datos exclusiva. Envía el ACK únicamente tras persistir correctamente.

---

## 🌐 3. Matriz de Infraestructura, IPs y Puertos

### Instancias Amazon EC2
| Rol | Nombre Instancia | IP Privada (VPC) | Puerto Servicio | Protocolo / Propósito |
| :--- | :--- | :--- | :---: | :--- |
| **Broker** | `rabbitmq` | `172.31.44.204` | `5672` / `15672` | AMQP 0-9-1 interno / Consola Web Management |
| **Publicador** | `mc_ventas_seccion1` | `172.31.39.222` | `8080` / `8082` | HTTP REST API / Publicador de eventos |
| **Consumidor** | `mc_pedidos_seccion1` | `172.31.36.195` | `8081` | Listener de RabbitMQ / Consumidor |

### Bases de Datos Amazon RDS (Persistencia Aislada)
| Servicio | Identificador RDS | Endpoint DNS | Base de Datos | Usuario / Clave |
| :--- | :--- | :--- | :---: | :--- |
| **RDS 1 (Publicador)** | `ventas-seccion-1` | `ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306` | `ventas_publicador` / `mesatech_catalogo` | `admin` / `Monikako2!` |
| **RDS 2 (Consumidor)** | `pedidos-seccion-1` | `pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306` | `ventas_consumidor` / `mesatech_solicitudes` | `admin` / `Monikako2!` |

---

## 🚀 4. Comandos de Arranque y Prueba en AWS

### A. Broker RabbitMQ (EC2 C)
```bash
docker compose ps
# Si está detenido:
docker compose up -d
```
* Acceso Web: `http://<IP_PUBLICA_EC2_RABBIT>:15672` (Credenciales: `guest` / `guest` o `admin` / `admin123`).

### B. Consumidor (EC2 B)
```bash
nohup java -jar ~/ventas-consumidor-0.0.1-SNAPSHOT.jar \
  --spring.datasource.url='jdbc:mysql://pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/ventas_consumidor' \
  --spring.datasource.username='admin' \
  --spring.datasource.password='Monikako2!' \
  --spring.rabbitmq.host='172.31.44.204' \
  --spring.rabbitmq.port=5672 \
  --spring.rabbitmq.username='ventas_consumidor' \
  --spring.rabbitmq.password='ventas123' > ~/app.log 2>&1 &
```

### C. Publicador (EC2 A)
```bash
nohup java -jar ~/ventas-0.0.1-SNAPSHOT.jar \
  --server.port=8080 \
  --spring.datasource.url='jdbc:mysql://ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/ventas_publicador' \
  --spring.datasource.username='admin' \
  --spring.datasource.password='Monikako2!' \
  --spring.rabbitmq.host='172.31.44.204' \
  --spring.rabbitmq.port=5672 \
  --spring.rabbitmq.username='ventas_publicador' \
  --spring.rabbitmq.password='ventas123' > ~/app.log 2>&1 &
```

### D. Prueba de Flujo Completo (Publicar Evento)
```bash
curl -X POST http://<IP_PUBLICA_EC2_A>:8080/api/v1/ventas \
  -H "Content-Type: application/json" \
  -d '[{"productoId": 101, "nombre": "Teclado Mecanico", "precio": 45000, "cantidad": 2}]'
```
* **Resultado:** El publicador responde `201 Created` y guarda en RDS 1. RabbitMQ enruta el evento y el consumidor en EC2 B guarda inmediatamente en RDS 2.
