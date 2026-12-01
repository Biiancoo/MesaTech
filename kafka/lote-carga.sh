#!/usr/bin/env bash
# ============================================================
# Publica un lote de eventos VALIDOS en "solicitudes.creadas" para
# reproducir consumer lag (aumento de demanda).
# Siempre usa la misma distribucion de keys (solicitud-1001 ... solicitud-1030)
# para que las corridas con concurrencia 1 y 3 sean comparables.
# Uso: ./lote-carga.sh [cantidad]     (por defecto 600)
# ============================================================
N=${1:-600}
LOTE=$(date +%s)                      # identifica la corrida (va dentro del eventId)
FECHA=$(date -u +%Y-%m-%dT%H:%M:%SZ)
PRIORIDADES=(ALTA MEDIA BAJA)

for i in $(seq 1 "$N"); do
  ID=$((1001 + i % 30))
  PRIORIDAD=${PRIORIDADES[$((i % 3))]}
  # key|json   (eventId = <lote>-0000-4000-8000-<i>, formato UUID de 36 caracteres)
  printf 'solicitud-%d|{"eventId":"%08x-0000-4000-8000-%012x","solicitudId":%d,"prioridad":"%s","fechaEvento":"%s"}\n' \
    "$ID" "$LOTE" "$i" "$ID" "$PRIORIDAD" "$FECHA"
done | docker exec -i kafka kafka-console-producer \
  --bootstrap-server localhost:29092 --topic solicitudes.creadas \
  --property parse.key=true --property key.separator='|'

echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) Lote publicado: $N eventos en solicitudes.creadas (lote $LOTE)"
