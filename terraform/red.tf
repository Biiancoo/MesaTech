# ============================================================
# Red: se usa la VPC por defecto de la cuenta (simple, como en AWS Academy)
# y un Security Group por componente, abriendo solo lo necesario.
# ============================================================

data "aws_vpc" "default" {
  default = true
}

# Subred de la zona "a" (us-east-1e no ofrece instancias t3)
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "availability-zone"
    values = ["${var.region}a"]
  }
}

# ---------- BFF: recibe trafico de API Gateway ----------
resource "aws_security_group" "bff" {
  name        = "mesatech-bff"
  description = "BFF: 8080 desde API Gateway (HTTP API no tiene IP fija), SSH desde mi IP"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "API Gateway hacia el BFF (el BFF valida el token JWT)"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- MS Catalogo: solo el BFF llega al 8082 ----------
resource "aws_security_group" "catalogo" {
  name        = "mesatech-catalogo"
  description = "MS Catalogo: 8082 solo desde el BFF"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 8082
    to_port         = 8082
    protocol        = "tcp"
    security_groups = [aws_security_group.bff.id]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- MS Solicitudes: solo el BFF llega al 8081 ----------
resource "aws_security_group" "solicitudes" {
  name        = "mesatech-solicitudes"
  description = "MS Solicitudes: 8081 solo desde el BFF"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 8081
    to_port         = 8081
    protocol        = "tcp"
    security_groups = [aws_security_group.bff.id]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- RabbitMQ: 5672 desde los microservicios, consola 15672 desde mi IP ----------
resource "aws_security_group" "rabbitmq" {
  name        = "mesatech-rabbitmq"
  description = "RabbitMQ: AMQP desde los microservicios, consola web desde mi IP"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "AMQP"
    from_port       = 5672
    to_port         = 5672
    protocol        = "tcp"
    security_groups = [aws_security_group.catalogo.id, aws_security_group.solicitudes.id]
  }
  ingress {
    description = "Consola de administracion"
    from_port   = 15672
    to_port     = 15672
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- Kafka: 9092 desde los microservicios, Kafka UI 8090 desde mi IP ----------
resource "aws_security_group" "kafka" {
  name        = "mesatech-kafka"
  description = "Kafka: 9092 desde los microservicios, Kafka UI desde mi IP"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "Kafka broker"
    from_port       = 9092
    to_port         = 9092
    protocol        = "tcp"
    security_groups = [aws_security_group.catalogo.id, aws_security_group.solicitudes.id]
  }
  ingress {
    description = "Kafka UI (no pide usuario/clave: solo mi IP)"
    from_port   = 8090
    to_port     = 8090
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- RDS: cada base solo acepta a su microservicio ----------
resource "aws_security_group" "rds_catalogo" {
  name        = "mesatech-rds-catalogo"
  description = "RDS Catalogo: MySQL solo desde MS Catalogo"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.catalogo.id]
  }
}

resource "aws_security_group" "rds_solicitudes" {
  name        = "mesatech-rds-solicitudes"
  description = "RDS Solicitudes: MySQL solo desde MS Solicitudes"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.solicitudes.id]
  }
}
