#!/usr/bin/env bash
# ============================================================
# Revisa que TODO MesaTech este arriba en AWS antes de presentar.
# Uso: bash terraform/ops/verificar.sh
# ============================================================
cd "$(dirname "$0")"
FALLAS=0

ok()    { echo "  [OK]    $1"; }
falla() { echo "  [FALLO] $1"; FALLAS=$((FALLAS + 1)); }
revisar() { if [ "$2" = "$3" ]; then ok "$1"; else falla "$1 (esperado: $3, obtenido: $2)"; fi; }

echo "== Credenciales de AWS"
if aws sts get-caller-identity > /dev/null 2>&1; then ok "credenciales vigentes"; else
  falla "credenciales vencidas: AWS Academy > Start Lab > AWS Details > AWS CLI y pegar en ~/.aws/credentials"; exit 1; fi

echo "== API Gateway -> BFF"
API=$(aws apigatewayv2 get-apis --query "Items[?Name=='mesatech-api'].ApiEndpoint | [0]" --output text | tr -d '\r')
echo "  URL: $API"
revisar "GET /v2/version (sin token) responde 200" "$(curl -s -o /dev/null -m 10 -w '%{http_code}' "$API/v2/version")" "200"
revisar "GET /v1/solicitudes sin token es rechazado (401)" "$(curl -s -o /dev/null -m 10 -w '%{http_code}' "$API/v1/solicitudes")" "401"

echo "== Microservicios (systemd)"
for s in bff catalogo solicitudes; do
  revisar "$s-service activo" "$(bash ssh-ec2.sh $s "systemctl is-active $s-service" 2>/dev/null)" "active"
done

echo "== RabbitMQ"
USUARIOS=$(bash ssh-ec2.sh rabbitmq "sudo docker exec rabbitmq rabbitmqctl -q list_users" 2>/dev/null)
echo "$USUARIOS" | grep -q catalogo_publicador && echo "$USUARIOS" | grep -q solicitudes_consumidor \
  && ok "usuarios catalogo_publicador y solicitudes_consumidor" || falla "faltan usuarios en RabbitMQ"
revisar "vhost mesatech" "$(bash ssh-ec2.sh rabbitmq "sudo docker exec rabbitmq rabbitmqctl -q list_vhosts | grep -c mesatech" 2>/dev/null)" "1"

echo "== Kafka"
revisar "contenedores zookeeper, kafka y kafka-ui corriendo" \
  "$(bash ssh-ec2.sh kafka "sudo docker ps --format '{{.Names}}' | grep -cE '^(zookeeper|kafka|kafka-ui)$'" 2>/dev/null)" "3"
revisar "4 topicos con 3 particiones" \
  "$(bash ssh-ec2.sh kafka "sudo docker exec kafka kafka-topics --describe --bootstrap-server localhost:29092 2>/dev/null | grep -E 'Topic: (solicitudes|catalogo|mesatech)' | grep -c 'PartitionCount: 3'" 2>/dev/null)" "4"
revisar "3 consumer groups con miembros activos" \
  "$(bash ssh-ec2.sh kafka "for g in solicitudes-atencion-group solicitudes-seguimiento-group catalogo-revision-group; do sudo docker exec kafka kafka-consumer-groups --bootstrap-server localhost:29092 --describe --group \$g 2>/dev/null | grep -q consumer- && echo si; done | grep -c si" 2>/dev/null)" "3"

KAFKA_IP=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=mesatech-kafka" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text | tr -d '\r')
RABBIT_IP=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=mesatech-rabbitmq" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text | tr -d '\r')

echo
echo "API Gateway (React):  $API"
echo "Kafka UI:             http://$KAFKA_IP:8090"
echo "RabbitMQ consola:     http://$RABBIT_IP:15672"
echo
if [ "$FALLAS" = 0 ]; then echo "TODO OK: listo para presentar"; else echo "$FALLAS revision(es) con FALLO"; exit 1; fi
