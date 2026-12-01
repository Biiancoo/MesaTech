# ============================================================
# Datos que se muestran al terminar "terraform apply"
# ============================================================

output "api_gateway_url" {
  description = "URL que debe usar React (bffBaseUrl en mesatech-frontend/src/authConfig.js)"
  value       = aws_apigatewayv2_api.mesatech.api_endpoint
}

output "prueba_rapida" {
  description = "Debe responder 200 sin token"
  value       = "${aws_apigatewayv2_api.mesatech.api_endpoint}/v2/version"
}

output "kafka_ui_url" {
  value = "http://${aws_instance.kafka.public_ip}:8090"
}

output "rabbitmq_admin_url" {
  value = "http://${aws_instance.rabbitmq.public_ip}:15672"
}

output "ec2_ips_publicas" {
  description = "Para entrar por SSH: ssh -i labsuser.pem ubuntu@<ip>"
  value = {
    bff         = aws_eip.bff.public_ip
    catalogo    = aws_instance.catalogo.public_ip
    solicitudes = aws_instance.solicitudes.public_ip
    rabbitmq    = aws_instance.rabbitmq.public_ip
    kafka       = aws_instance.kafka.public_ip
  }
}

output "ec2_ips_privadas" {
  value = {
    bff         = aws_instance.bff.private_ip
    catalogo    = aws_instance.catalogo.private_ip
    solicitudes = aws_instance.solicitudes.private_ip
    rabbitmq    = aws_instance.rabbitmq.private_ip
    kafka       = aws_instance.kafka.private_ip
  }
}

output "rds_endpoints" {
  value = {
    catalogo    = aws_db_instance.catalogo.address
    solicitudes = aws_db_instance.solicitudes.address
  }
}
