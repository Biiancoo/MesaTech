#!/usr/bin/env bash
# ============================================================
# Carga datos de prueba identificables en AWS para la presentacion:
#   1. categorias (Catalogo -> RabbitMQ -> Solicitudes)
#   2. solicitudes de distintas prioridades (topico solicitudes.creadas)
#   3. ciclo completo de estados de una solicitud y una cancelada (solicitudes.estado-cambiado)
#   4. correccion de formato y cambio real de prioridad (catalogo.prioridad-cambiada)
#   5. los 6 JSON de pruebas/: invalido y luego valido con la misma key
# Las operaciones 1-4 se hacen desde la EC2 del BFF (unica que llega a los microservicios).
# Uso: bash terraform/ops/preparar-demo.sh
# ============================================================
set -e
cd "$(dirname "$0")"

ip_privada() {
  aws ec2 describe-instances --filters "Name=tag:Name,Values=$1" "Name=instance-state-name,Values=running" \
    --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text | tr -d '\r'
}
CAT="http://$(ip_privada mesatech-ms-catalogo):8082/v1/catalogo/categorias"
SOL="http://$(ip_privada mesatech-ms-solicitudes):8081/v1/solicitudes"

echo "== 1-4) Operaciones reales de negocio (desde la EC2 del BFF)"
bash ssh-ec2.sh bff "bash -s" <<EOF
set -e
J='Content-Type: application/json'
id() { grep -o '"id":[0-9]*' | head -1 | cut -d: -f2; }

echo "-- Categorias (llegan a Solicitudes por RabbitMQ)"
C1=\$(curl -s -X POST $CAT -H "\$J" -d '{"nombre":"Demo Redes","descripcion":"VPN y conectividad","prioridad":"ALTA"}' | id)
C2=\$(curl -s -X POST $CAT -H "\$J" -d '{"nombre":"Demo Hardware","descripcion":"Equipos","prioridad":"MEDIA"}' | id)
C3=\$(curl -s -X POST $CAT -H "\$J" -d '{"nombre":"Demo Software","descripcion":"Aplicaciones","prioridad":"BAJA"}' | id)
echo "   categorias creadas: \$C1 \$C2 \$C3"; sleep 3
echo "   replica local en Solicitudes: \$(curl -s $SOL/categorias | grep -o '"categoriaId"' | wc -l) categorias"

echo "-- Solicitudes (ALTA -> PREFERENTE, resto -> NORMAL)"
S1=\$(curl -s -X POST $SOL -H "\$J" -d "{\"titulo\":\"Demo VPN caida\",\"descripcion\":\"Sin acceso remoto\",\"prioridad\":\"ALTA\",\"categoriaId\":\$C1}" | id)
S2=\$(curl -s -X POST $SOL -H "\$J" -d "{\"titulo\":\"Demo notebook lento\",\"descripcion\":\"Tarda en iniciar\",\"prioridad\":\"MEDIA\",\"categoriaId\":\$C2}" | id)
S3=\$(curl -s -X POST $SOL -H "\$J" -d "{\"titulo\":\"Demo licencia Office\",\"descripcion\":\"Por vencer\",\"prioridad\":\"BAJA\",\"categoriaId\":\$C3}" | id)
S4=\$(curl -s -X POST $SOL -H "\$J" -d "{\"titulo\":\"Demo servidor sin red\",\"descripcion\":\"Caida total\",\"prioridad\":\"ALTA\",\"categoriaId\":\$C1}" | id)
S5=\$(curl -s -X POST $SOL -H "\$J" -d "{\"titulo\":\"Demo impresora\",\"descripcion\":\"Atasco de papel\",\"prioridad\":\"MEDIA\",\"categoriaId\":\$C2}" | id)
echo "   solicitudes creadas: \$S1 \$S2 \$S3 \$S4 \$S5"

echo "-- Estados: solicitud \$S1 recorre todo el flujo (misma key -> misma particion, offsets crecientes)"
for e in ASIGNADA EN_PROCESO RESUELTA CERRADA; do
  curl -s -o /dev/null -w "   \$S1 -> \$e: HTTP %{http_code}\n" -X PUT "$SOL/\$S1/estado?nuevoEstado=\$e"; sleep 1
done
curl -s -o /dev/null -w "   \$S2 -> CANCELADA: HTTP %{http_code}\n" -X PUT "$SOL/\$S2/estado?nuevoEstado=CANCELADA"

echo "-- Prioridad de la categoria \$C2: MEDIA -> ' media ' (formato) -> ALTA (revision)"
curl -s -o /dev/null -w "   formato: HTTP %{http_code}\n" -X PUT $CAT/\$C2 -H "\$J" -d '{"nombre":"Demo Hardware","descripcion":"Equipos","prioridad":" media "}'
sleep 1
curl -s -o /dev/null -w "   revision: HTTP %{http_code}\n" -X PUT $CAT/\$C2 -H "\$J" -d '{"nombre":"Demo Hardware","descripcion":"Equipos","prioridad":"ALTA"}'
EOF

echo "== 5) Validacion: JSON invalido y luego valido con la misma key (desde la EC2 de Kafka)"
bash ssh-ec2.sh kafka "cd /opt/mesatech && \
  sudo bash kafka/publicar-json.sh solicitudes.creadas solicitud-9001 pruebas/solicitud-creada-invalido.json && \
  sudo bash kafka/publicar-json.sh solicitudes.creadas solicitud-9001 pruebas/solicitud-creada-valido.json && \
  sudo bash kafka/publicar-json.sh solicitudes.estado-cambiado solicitud-9001 pruebas/estado-cambiado-invalido.json && \
  sudo bash kafka/publicar-json.sh solicitudes.estado-cambiado solicitud-9001 pruebas/estado-cambiado-valido.json && \
  sudo bash kafka/publicar-json.sh catalogo.prioridad-cambiada categoria-501 pruebas/prioridad-cambiada-invalido.json && \
  sudo bash kafka/publicar-json.sh catalogo.prioridad-cambiada categoria-501 pruebas/prioridad-cambiada-valido.json" 2>&1 | grep -v WARN

sleep 5
echo "== Resultado en los logs"
# Cuenta cuantos eventos hubo por topico y decision (o rechazo)
for s in solicitudes catalogo; do
  bash ssh-ec2.sh $s "sudo grep -h 'KAFKA_CONSUMO\|KAFKA_RECHAZO' /var/log/mesatech/$s-service.log \
    | sed -E 's/.*topico=([^ ]+).*resultado=([A-Z_]+)( decision=([A-Z_]+))?.*/\1 \2 \4/' | sort | uniq -c"
done
echo
echo "Listo. Para revisar un evento: bash terraform/ops/ssh-ec2.sh solicitudes \"sudo grep <eventId> /var/log/mesatech/solicitudes-service.log\""
