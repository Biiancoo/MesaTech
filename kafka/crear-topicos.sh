#!/usr/bin/env bash
# ============================================================
# Crea los 3 topicos de negocio + 1 topico auxiliar de rechazos,
# todos con exactamente 3 particiones (requisito EP3).
# Uso: ./crear-topicos.sh   (con el contenedor "kafka" levantado)
# ============================================================
TOPICOS="solicitudes.creadas solicitudes.estado-cambiado catalogo.prioridad-cambiada mesatech.eventos-rechazados"

for t in $TOPICOS; do
  docker exec kafka kafka-topics --create --if-not-exists \
    --bootstrap-server localhost:29092 \
    --topic "$t" --partitions 3 --replication-factor 1
done

# Verificacion: debe mostrar PartitionCount: 3 en cada topico
for t in $TOPICOS; do
  docker exec kafka kafka-topics --describe --bootstrap-server localhost:29092 --topic "$t"
done
