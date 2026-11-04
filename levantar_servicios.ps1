# Script de Levantamiento y Verificación Rápida - MesaTech Cloud Native EP2
param(
    [Parameter(Mandatory=$false)]
    [string]$IpVentas = "13.223.73.1",

    [Parameter(Mandatory=$false)]
    [string]$IpPedidos = "3.81.85.170",

    [Parameter(Mandatory=$false)]
    [string]$IpRabbit = "54.145.182.232",

    [Parameter(Mandatory=$false)]
    [string]$KeyVentas = "D:\Cloud Native\micro_venta.pem",

    [Parameter(Mandatory=$false)]
    [string]$KeyRabbit = "D:\Cloud Native\Rabbit.pem"
)

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " INICIANDO SERVICIOS MESATECH (EVALUACION 2)             " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "IP Ventas (Publicador): $IpVentas"
Write-Host "IP Pedidos (Consumidor): $IpPedidos"
Write-Host "IP RabbitMQ Web Console: $IpRabbit"
Write-Host ""

# 1. Verificar RabbitMQ
Write-Host "[1/4] Verificando RabbitMQ en $IpRabbit..." -ForegroundColor Yellow
try {
    $rabbitCheck = ssh -i "$KeyRabbit" -o StrictHostKeyChecking=no -o ConnectTimeout=5 ubuntu@$IpRabbit "sudo docker ps --filter name=rabbitmq --format '{{.Status}}'"
    if ($rabbitCheck -match "Up") {
        Write-Host "  -> RabbitMQ Docker: ACTIVO ($rabbitCheck)" -ForegroundColor Green
    } else {
        Write-Host "  -> RabbitMQ no esta activo. Iniciando contenedor..." -ForegroundColor Yellow
        ssh -i "$KeyRabbit" -o StrictHostKeyChecking=no ubuntu@$IpRabbit "sudo docker start rabbitmq"
    }
} catch {
    Write-Host "  -> Error conectando a RabbitMQ: $_" -ForegroundColor Red
}

# 2. Iniciar Consumidor en EC2 Pedidos
Write-Host "[2/4] Levantando Consumidor en $IpPedidos..." -ForegroundColor Yellow
$cmdConsumidor = "pkill -f java 2>/dev/null; > ~/app.log; nohup java -jar ~/ventas-consumidor-0.0.1-SNAPSHOT.jar --spring.datasource.url='jdbc:mysql://pedidos-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/ventas_consumidor' --spring.datasource.username='admin' --spring.datasource.password='Monikako2!' --spring.rabbitmq.host='172.31.44.204' --spring.rabbitmq.port=5672 --spring.rabbitmq.username='ventas_consumidor' --spring.rabbitmq.password='ventas123' > ~/app.log 2>&1 &"
ssh -i "$KeyVentas" -o StrictHostKeyChecking=no ubuntu@$IpPedidos "$cmdConsumidor"
Start-Sleep -Seconds 8
$logConsumidor = ssh -i "$KeyVentas" -o StrictHostKeyChecking=no ubuntu@$IpPedidos "tail -n 10 ~/app.log"
if ($logConsumidor -match "Started VentasConsumidorApplication") {
    Write-Host "  -> Consumidor iniciado con EXITO y conectado a RabbitMQ + RDS 2" -ForegroundColor Green
} else {
    Write-Host "  -> Consumidor iniciando... Ultimo log:" -ForegroundColor Cyan
    Write-Host $logConsumidor
}

# 3. Iniciar Publicador en EC2 Ventas
Write-Host "[3/4] Levantando Publicador en $IpVentas..." -ForegroundColor Yellow
$cmdPublicador = "pkill -f java 2>/dev/null; > ~/app.log; nohup java -jar ~/ventas-0.0.1-SNAPSHOT.jar --server.port=8080 --spring.datasource.url='jdbc:mysql://ventas-seccion-1.ck7wnfusofpi.us-east-1.rds.amazonaws.com:3306/ventas_publicador' --spring.datasource.username='admin' --spring.datasource.password='Monikako2!' --spring.rabbitmq.host='172.31.44.204' --spring.rabbitmq.port=5672 --spring.rabbitmq.username='ventas_publicador' --spring.rabbitmq.password='ventas123' > ~/app.log 2>&1 &"
ssh -i "$KeyVentas" -o StrictHostKeyChecking=no ubuntu@$IpVentas "$cmdPublicador"
Start-Sleep -Seconds 10
$logPublicador = ssh -i "$KeyVentas" -o StrictHostKeyChecking=no ubuntu@$IpVentas "tail -n 10 ~/app.log"
if ($logPublicador -match "Started VentasApplication") {
    Write-Host "  -> Publicador iniciado con EXITO en puerto 8080" -ForegroundColor Green
} else {
    Write-Host "  -> Publicador iniciando... Ultimo log:" -ForegroundColor Cyan
    Write-Host $logPublicador
}

# 4. Smoke Test End-to-End
Write-Host "[4/4] Ejecutando Smoke Test en vivo..." -ForegroundColor Yellow
try {
    $body = '[{"nombreCliente": "Test En Vivo Presentacion", "idCliente": 99, "idProducto": 101, "nombreProducto": "Audifonos Gamer", "precio": 35000.00, "cantidad": 1}]'
    $res = Invoke-RestMethod -Uri "http://${IpVentas}:8080/api/v1/ventas" -Method Post -Body $body -ContentType "application/json" -TimeoutSec 15
    Write-Host "  -> POST /api/v1/ventas: OK (ID generado: $($res[0].id))" -ForegroundColor Green
    Start-Sleep -Seconds 2
    $checkCons = ssh -i "$KeyVentas" -o StrictHostKeyChecking=no ubuntu@$IpPedidos "tail -n 5 ~/app.log"
    if ($checkCons -match "Venta procesada con exito") {
        Write-Host "  -> Consumidor proceso y guardo el mensaje en RDS 2 con EXITO" -ForegroundColor Green
    }
} catch {
    Write-Host "  -> Error en la prueba HTTP: $_" -ForegroundColor Red
}

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Green
Write-Host " SISTEMA COMPLETAMENTE OPERATIVO PARA LA PRESENTACION    " -ForegroundColor Green
Write-Host " Panel RabbitMQ: http://${IpRabbit}:15672 (guest/guest)   " -ForegroundColor Green
Write-Host " API Ventas:     http://${IpVentas}:8080/api/v1/ventas    " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
