# ============================================================
# API Gateway (HTTP API): punto de entrada de React.
# Reenvia TODAS las rutas (/v1/..., /v2/...) al BFF tal cual,
# incluyendo el header Authorization con el token de Entra ID.
# ============================================================

resource "aws_apigatewayv2_api" "mesatech" {
  name          = "mesatech-api"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "bff" {
  api_id             = aws_apigatewayv2_api.mesatech.id
  integration_type   = "HTTP_PROXY"
  integration_method = "ANY"
  integration_uri    = "http://${aws_eip.bff.public_ip}:8080/{proxy}"
}

# Cualquier metodo y cualquier ruta -> BFF
resource "aws_apigatewayv2_route" "todo" {
  api_id    = aws_apigatewayv2_api.mesatech.id
  route_key = "ANY /{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.bff.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.mesatech.id
  name        = "$default"
  auto_deploy = true
}
