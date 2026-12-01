#!/usr/bin/env bash
# ============================================================
# Levanta un microservicio en local apuntando a los contenedores de
# entorno-local (MySQL "RDS" propio + RabbitMQ) y a Kafka.
# Uso:  ./iniciar-servicio.sh catalogo
#       ./iniciar-servicio.sh solicitudes
#       KAFKA_CONCURRENCIA=1 KAFKA_RETARDO_MS=50 ./iniciar-servicio.sh solicitudes
# Los logs quedan en logs/<servicio>-service.log (raiz del proyecto).
# ============================================================
set -e
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
source "$RAIZ/entorno-local/.env"   # DB_PASSWORD y RABBIT_PASSWORD (archivo no versionado)

case "$1" in
  catalogo)    PUERTO_DB=3307; BASE=mesatech_catalogo ;;
  solicitudes) PUERTO_DB=3308; BASE=mesatech_solicitudes ;;
  *) echo "Uso: $0 catalogo|solicitudes"; exit 1 ;;
esac

export SPRING_DATASOURCE_URL="jdbc:mysql://localhost:${PUERTO_DB}/${BASE}?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC"
export SPRING_DATASOURCE_USERNAME=admin
export SPRING_DATASOURCE_PASSWORD="$DB_PASSWORD"
export RABBITMQ_USERNAME=mesatech
export RABBITMQ_PASSWORD="$RABBIT_PASSWORD"
export KAFKA_BOOTSTRAP_SERVERS="${KAFKA_BOOTSTRAP_SERVERS:-localhost:9092}"
export LOG_FILE="$RAIZ/logs/$1-service.log"

cd "$RAIZ/mesatech-backend/$1-service"
./gradlew -q bootJar
exec java -jar build/libs/$1-service-0.0.1-SNAPSHOT.jar
