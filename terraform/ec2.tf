# ============================================================
# 5 EC2 (Ubuntu 24.04, como en la guia de Kafka del profesor):
#   kafka, rabbitmq, catalogo, solicitudes y bff.
# Cada una se configura sola al arrancar con un script (user_data, carpeta scripts/):
#   - kafka / rabbitmq: Docker
#   - microservicios: git clone del repo + gradlew bootJar + servicio systemd
# Las EC2 se comunican por IP PRIVADA (no cambia aunque se detengan y vuelvan a encender).
# ============================================================

# Imagen oficial de Ubuntu 24.04 (Canonical)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

locals {
  subnet_id = data.aws_subnets.default.ids[0]

  # Cadenas JDBC hacia cada RDS (endpoint = host:3306)
  jdbc_catalogo    = "jdbc:mysql://${aws_db_instance.catalogo.endpoint}/mesatech_catalogo?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC"
  jdbc_solicitudes = "jdbc:mysql://${aws_db_instance.solicitudes.endpoint}/mesatech_solicitudes?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC"
}

# ---------- Kafka + ZooKeeper + Kafka UI ----------
resource "aws_instance" "kafka" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.tipo_instancia_kafka
  key_name               = var.key_name
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.kafka.id]

  user_data = templatefile("${path.module}/scripts/kafka.sh.tftpl", {
    repo_url   = var.repo_url
    git_branch = var.git_branch
  })

  root_block_device {
    volume_size = 20
  }

  # El script de arranque solo corre al crear la EC2: cambiarlo despues no debe reiniciarla
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = { Name = "mesatech-kafka" }
}

# ---------- RabbitMQ (flujo de categorias de la EP2) ----------
resource "aws_instance" "rabbitmq" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.tipo_instancia_app
  key_name               = var.key_name
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.rabbitmq.id]

  user_data = templatefile("${path.module}/scripts/rabbitmq.sh.tftpl", {
    rabbit_admin_password       = var.rabbit_admin_password
    rabbit_catalogo_password    = var.rabbit_catalogo_password
    rabbit_solicitudes_password = var.rabbit_solicitudes_password
  })

  # El script de arranque solo corre al crear la EC2: cambiarlo despues no debe reiniciarla
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = { Name = "mesatech-rabbitmq" }
}

# ---------- MS Catalogo ----------
resource "aws_instance" "catalogo" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.tipo_instancia_app
  key_name               = var.key_name
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.catalogo.id]

  user_data = templatefile("${path.module}/scripts/microservicio.sh.tftpl", {
    repo_url   = var.repo_url
    git_branch = var.git_branch
    servicio   = "catalogo-service"
    # Variables de entorno que lee application.properties
    variables_entorno = <<-EOT
      SPRING_DATASOURCE_URL=${local.jdbc_catalogo}
      SPRING_DATASOURCE_USERNAME=${var.db_username}
      SPRING_DATASOURCE_PASSWORD=${var.db_password}
      RABBITMQ_HOST=${aws_instance.rabbitmq.private_ip}
      RABBITMQ_USERNAME=catalogo_publicador
      RABBITMQ_PASSWORD=${var.rabbit_catalogo_password}
      KAFKA_BOOTSTRAP_SERVERS=${aws_instance.kafka.private_ip}:9092
      LOG_FILE=/var/log/mesatech/catalogo-service.log
    EOT
  })

  # El script de arranque solo corre al crear la EC2: cambiarlo despues no debe reiniciarla
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = { Name = "mesatech-ms-catalogo" }
}

# ---------- MS Solicitudes ----------
resource "aws_instance" "solicitudes" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.tipo_instancia_app
  key_name               = var.key_name
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.solicitudes.id]

  user_data = templatefile("${path.module}/scripts/microservicio.sh.tftpl", {
    repo_url          = var.repo_url
    git_branch        = var.git_branch
    servicio          = "solicitudes-service"
    variables_entorno = <<-EOT
      SPRING_DATASOURCE_URL=${local.jdbc_solicitudes}
      SPRING_DATASOURCE_USERNAME=${var.db_username}
      SPRING_DATASOURCE_PASSWORD=${var.db_password}
      RABBITMQ_HOST=${aws_instance.rabbitmq.private_ip}
      RABBITMQ_USERNAME=solicitudes_consumidor
      RABBITMQ_PASSWORD=${var.rabbit_solicitudes_password}
      KAFKA_BOOTSTRAP_SERVERS=${aws_instance.kafka.private_ip}:9092
      LOG_FILE=/var/log/mesatech/solicitudes-service.log
    EOT
  })

  # El script de arranque solo corre al crear la EC2: cambiarlo despues no debe reiniciarla
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = { Name = "mesatech-ms-solicitudes" }
}

# ---------- BFF ----------
resource "aws_instance" "bff" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.tipo_instancia_app
  key_name               = var.key_name
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.bff.id]

  user_data = templatefile("${path.module}/scripts/microservicio.sh.tftpl", {
    repo_url   = var.repo_url
    git_branch = var.git_branch
    servicio   = "bff-service"
    # Spring Boot toma SERVICES_CATALOGO_URL como services.catalogo.url (relaxed binding)
    variables_entorno = <<-EOT
      SERVICES_CATALOGO_URL=http://${aws_instance.catalogo.private_ip}:8082
      SERVICES_SOLICITUDES_URL=http://${aws_instance.solicitudes.private_ip}:8081
      LOGGING_FILE_NAME=/var/log/mesatech/bff-service.log
    EOT
  })

  # El script de arranque solo corre al crear la EC2: cambiarlo despues no debe reiniciarla
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = { Name = "mesatech-bff" }
}

# IP fija para el BFF: API Gateway apunta a esta IP y no cambia si la EC2 se reinicia
resource "aws_eip" "bff" {
  instance = aws_instance.bff.id
  domain   = "vpc"
  tags     = { Name = "mesatech-bff-eip" }
}
