#!/usr/bin/env bash
# ============================================================
# Mide el consumer lag de un grupo en un topico, por particion, cada pocos segundos.
# LAG = LOG-END-OFFSET - CURRENT-OFFSET  (y se suma el total de las 3 particiones)
# Termina cuando el lag vuelve a 0 despues de haber subido (recuperacion),
# o al llegar al maximo de muestras.
# Uso: ./medir-lag.sh <grupo> <topico> [max_muestras]
# Ej.: ./medir-lag.sh solicitudes-atencion-group solicitudes.creadas
# ============================================================
GRUPO="$1"; TOPICO="$2"; MAX=${3:-60}
VIO_LAG=0

echo "HORA_UTC PARTICION CURRENT-OFFSET LOG-END-OFFSET LAG CONSUMER-ID"
for n in $(seq 1 "$MAX"); do
  HORA=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  SALIDA=$(docker exec kafka kafka-consumer-groups --bootstrap-server localhost:29092 \
             --describe --group "$GRUPO" 2>/dev/null)

  # Columnas: GROUP TOPIC PARTITION CURRENT-OFFSET LOG-END-OFFSET LAG CONSUMER-ID ...
  TOTAL=$(echo "$SALIDA" | awk -v t="$TOPICO" '$2==t {s+=$6} END {print s+0}')
  echo "$SALIDA" | awk -v t="$TOPICO" -v h="$HORA" '$2==t {print h, $3, $4, $5, $6, $7}' | sort -k2
  echo "$HORA TOTAL_LAG_GRUPO=$TOTAL"

  [ "$TOTAL" -gt 0 ] && VIO_LAG=1
  if [ "$VIO_LAG" = 1 ] && [ "$TOTAL" = 0 ]; then
    echo "$HORA RECUPERADO"
    break
  fi
  sleep 1
done
