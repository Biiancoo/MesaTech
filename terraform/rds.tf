# ============================================================
# Dos RDS MySQL: uno por microservicio (cada servicio escribe en su propio RDS).
# No son publicos: solo su microservicio puede conectarse (ver red.tf).
# ============================================================

resource "aws_db_instance" "catalogo" {
  identifier             = "mesatech-rds-catalogo"
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "mesatech_catalogo"
  username               = var.db_username
  password               = var.db_password
  vpc_security_group_ids = [aws_security_group.rds_catalogo.id]
  publicly_accessible    = false
  skip_final_snapshot    = true # para poder borrar sin dejar snapshots (ambiente academico)
}

resource "aws_db_instance" "solicitudes" {
  identifier             = "mesatech-rds-solicitudes"
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "mesatech_solicitudes"
  username               = var.db_username
  password               = var.db_password
  vpc_security_group_ids = [aws_security_group.rds_solicitudes.id]
  publicly_accessible    = false
  skip_final_snapshot    = true
}
