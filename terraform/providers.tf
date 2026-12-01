# ============================================================
# MesaTech EP3 - Infraestructura completa con Terraform
# Arquitectura del profesor:
#   React -> API Gateway -> BFF (EC2) -> MS Catalogo (EC2) / MS Solicitudes (EC2)
#   RabbitMQ (EC2) y Kafka + Kafka UI (EC2) entre los microservicios
#   Cada microservicio con su propio RDS MySQL
# ============================================================
terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  # Etiqueta comun para encontrar todo lo creado en la consola de AWS
  default_tags {
    tags = {
      Proyecto = "mesatech-ep3"
    }
  }
}
