# MesaTech EP3 — Despliegue completo en AWS con Terraform

Implementa la arquitectura del profesor (`arquitectura/`):

```
React (local) -> API Gateway -> BFF (EC2) -> MS Catalogo (EC2)    -> RDS Catalogo
                                          -> MS Solicitudes (EC2) -> RDS Solicitudes
                        RabbitMQ (EC2) <-> Catalogo / Solicitudes   (flujo EP2)
                Kafka + Kafka UI (EC2) <-> Catalogo / Solicitudes   (flujo EP3)
```

| Archivo | Qué crea |
|---|---|
| `red.tf` | Security Groups (cada componente abre solo lo necesario) en la VPC por defecto |
| `rds.tf` | 2 RDS MySQL (`mesatech_catalogo` y `mesatech_solicitudes`), no públicos |
| `ec2.tf` | 5 EC2 Ubuntu 24.04: kafka, rabbitmq, catalogo, solicitudes, bff (+ IP fija para el BFF) |
| `api_gateway.tf` | HTTP API que reenvía todas las rutas al BFF |
| `scripts/` | Lo que cada EC2 ejecuta al arrancar (Docker, o git clone + gradle + systemd) |
| `outputs.tf` | URLs e IPs al terminar |

## Pasos

1. **Credenciales de AWS Academy** (vencen cada ~4 h): Learner Lab → *Start Lab* → *AWS Details* → *AWS CLI: Show* y pegar
   el bloque en `~/.aws/credentials` (perfil `[default]`). Comprobar con `aws sts get-caller-identity`.
2. **Variables**: `cp terraform.tfvars.example terraform.tfvars` y completar (tu IP con `curl ifconfig.me` + `/32`, y claves).
3. Desplegar:
   ```bash
   cd terraform
   terraform init
   terraform plan
   terraform apply        # ~10-15 min (los RDS son lo más lento)
   ```
4. Esperar **~5-8 minutos más** a que las EC2 compilen y arranquen los servicios. Probar:
   ```bash
   curl $(terraform output -raw prueba_rapida)      # {"servicio":"bff-service",...}
   ```
5. **React**: poner `terraform output -raw api_gateway_url` en `bffBaseUrl` de `mesatech-frontend/src/authConfig.js` y `npm start`.
6. Kafka UI y la consola de RabbitMQ: `terraform output kafka_ui_url` / `rabbitmq_admin_url` (solo desde tu IP).

## Scripts para la presentación (`ops/`)

Solo necesitan credenciales de AWS vigentes y que tu IP esté en `mi_ip_cidr`. Buscan las EC2 por nombre,
así que no dependen del estado de Terraform.

```bash
bash terraform/ops/verificar.sh        # revisa API, BFF, microservicios, RabbitMQ, Kafka, tópicos y grupos -> "TODO OK"
bash terraform/ops/preparar-demo.sh    # carga categorías, solicitudes, estados, prioridades y los 6 JSON (válido/inválido)
bash terraform/ops/ssh-ec2.sh kafka    # entra por SSH a una EC2 (kafka|rabbitmq|catalogo|solicitudes|bff) sin bajar la llave
```

**El día de la presentación (~45 min antes):** *Start Lab* → copiar credenciales nuevas → si cambió tu IP,
actualizar `mi_ip_cidr` y `terraform apply` → `bash terraform/ops/verificar.sh`.

## Revisar una EC2

```bash
ssh -i labsuser.pem ubuntu@<ip>                 # labsuser.pem se descarga desde AWS Details
sudo tail -f /var/log/cloud-init-output.log      # instalación al arrancar
sudo tail -f /var/log/mesatech/*.log             # logs KAFKA_ENVIO / KAFKA_CONSUMO / KAFKA_RECHAZO
sudo systemctl status catalogo-service           # o solicitudes-service / bff-service
```

En la EC2 de Kafka: `cd /opt/mesatech/kafka` y se pueden usar los scripts `publicar-json.sh`, `lote-carga.sh`
y `medir-lag.sh` igual que en local (los JSON están en `/opt/mesatech/pruebas`).

## Notas

- Las EC2 se comunican por **IP privada**, que no cambia al detener y encender el laboratorio. El BFF tiene **Elastic IP**, así que API Gateway sigue funcionando.
- Las claves se pasan a las EC2 por `user_data` (las ven quienes tengan acceso a la cuenta de AWS). Es aceptable en un ambiente académico; en producción se usaría Secrets Manager.
- Para borrar todo: `terraform destroy`.
