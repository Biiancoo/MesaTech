#!/usr/bin/env bash
# ============================================================
# Publica un archivo JSON en un topico, con key (para las pruebas de validacion).
# Uso: ./publicar-json.sh <topico> <key> <archivo.json>
# Ej.: ./publicar-json.sh solicitudes.creadas solicitud-9001 ../pruebas/solicitud-creada-invalido.json
# ============================================================
TOPICO="$1"; KEY="$2"; ARCHIVO="$3"
if [ -z "$ARCHIVO" ]; then echo "Uso: $0 <topico> <key> <archivo.json>"; exit 1; fi

# El console-producer lee una linea por mensaje: se compacta el JSON a una sola linea
# y se antepone "key|" para enviarlo con key.
JSON=$(tr -d '\r\n' < "$ARCHIVO")
echo "${KEY}|${JSON}" | docker exec -i kafka kafka-console-producer \
  --bootstrap-server localhost:29092 --topic "$TOPICO" \
  --property parse.key=true --property key.separator='|'

echo "Publicado en $TOPICO con key=$KEY: $ARCHIVO"
