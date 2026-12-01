# ============================================================
# Variables. Los valores secretos van en terraform.tfvars
# (ver terraform.tfvars.example; ese archivo NO se sube al repo).
# ============================================================

variable "region" {
  description = "Region de AWS (AWS Academy usa us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "mi_ip_cidr" {
  description = "Tu IP publica en formato CIDR (ej. 190.20.30.40/32). Solo esa IP puede entrar por SSH y a Kafka UI / RabbitMQ admin"
  type        = string
}

variable "key_name" {
  description = "Par de llaves para SSH (en AWS Academy existe 'vockey')"
  type        = string
  default     = "vockey"
}

variable "repo_url" {
  description = "Repositorio publico desde donde cada EC2 descarga el codigo"
  type        = string
  default     = "https://github.com/Biiancoo/MesaTech.git"
}

variable "git_branch" {
  description = "Rama a desplegar (cambiar a 'main' cuando se haga merge del PR de la EP3)"
  type        = string
  default     = "ev3-kafka"
}

variable "tipo_instancia_app" {
  description = "Tipo de EC2 para BFF, microservicios y RabbitMQ"
  type        = string
  default     = "t3.small"
}

variable "tipo_instancia_kafka" {
  description = "Tipo de EC2 para Kafka + ZooKeeper + Kafka UI (necesita mas memoria)"
  type        = string
  default     = "t3.medium"
}

# ---------- Credenciales (solo letras y numeros para evitar problemas en scripts) ----------

variable "db_username" {
  description = "Usuario administrador de los dos RDS"
  type        = string
  default     = "admin"
}

variable "db_password" {
  description = "Clave de los dos RDS (minimo 8 caracteres, solo letras y numeros)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{8,40}$", var.db_password))
    error_message = "db_password: 8 a 40 caracteres, solo letras y numeros."
  }
}

variable "rabbit_admin_password" {
  description = "Clave del usuario 'admin' de RabbitMQ (consola web)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{8,40}$", var.rabbit_admin_password))
    error_message = "rabbit_admin_password: 8 a 40 caracteres, solo letras y numeros."
  }
}

variable "rabbit_catalogo_password" {
  description = "Clave del usuario RabbitMQ 'catalogo_publicador'"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{8,40}$", var.rabbit_catalogo_password))
    error_message = "rabbit_catalogo_password: 8 a 40 caracteres, solo letras y numeros."
  }
}

variable "rabbit_solicitudes_password" {
  description = "Clave del usuario RabbitMQ 'solicitudes_consumidor'"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{8,40}$", var.rabbit_solicitudes_password))
    error_message = "rabbit_solicitudes_password: 8 a 40 caracteres, solo letras y numeros."
  }
}
