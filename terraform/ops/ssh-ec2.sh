#!/usr/bin/env bash
# ============================================================
# Entra por SSH a una EC2 de MesaTech sin descargar la llave de AWS Academy:
# usa EC2 Instance Connect con una llave temporal propia (valida 60 s para conectarse).
# Requiere credenciales de AWS vigentes y que tu IP este en mi_ip_cidr.
#
# Uso:  ./ssh-ec2.sh <kafka|rabbitmq|catalogo|solicitudes|bff>              (sesion interactiva)
#       ./ssh-ec2.sh <ec2> "comando"                                        (ejecuta y sale)
# Ej.:  ./ssh-ec2.sh solicitudes "sudo tail -f /var/log/mesatech/solicitudes-service.log"
# ============================================================
set -e
N="$1"; shift || true

# Nombre de la EC2 en AWS (etiqueta Name puesta por Terraform)
case "$N" in
  kafka)       ETIQUETA=mesatech-kafka ;;
  rabbitmq)    ETIQUETA=mesatech-rabbitmq ;;
  catalogo)    ETIQUETA=mesatech-ms-catalogo ;;
  solicitudes) ETIQUETA=mesatech-ms-solicitudes ;;
  bff)         ETIQUETA=mesatech-bff ;;
  *) echo "Uso: $0 <kafka|rabbitmq|catalogo|solicitudes|bff> [\"comando\"]"; exit 1 ;;
esac

read -r ID IP <<< "$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=$ETIQUETA" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].[InstanceId,PublicIpAddress]' --output text | tr -d '\r')"
if [ -z "$ID" ] || [ "$ID" = "None" ]; then echo "No hay una EC2 $ETIQUETA encendida"; exit 1; fi

# Llave temporal (se crea una sola vez en tu PC)
LLAVE="$HOME/.ssh/mesatech-temporal"
mkdir -p "$HOME/.ssh"
[ -f "$LLAVE" ] || ssh-keygen -q -t ed25519 -N "" -f "$LLAVE"

aws ec2-instance-connect send-ssh-public-key --instance-id "$ID" --instance-os-user ubuntu \
  --ssh-public-key "$(cat "$LLAVE.pub")" > /dev/null

exec ssh -i "$LLAVE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
  ubuntu@"$IP" "$@"
