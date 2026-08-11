# creates an empty secret container in AWS Secrets Manager to hold the database credentials
resource "aws_secretsmanager_secret" "db" {
  name = "task-manager/${var.environment}/db"  # path-style name so dev and prod secrets are stored separately
}

# stores the actual database credentials inside the secret created above
resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id  # link this version to the secret container above
  secret_string = jsonencode({                 # store credentials as a JSON string so they can be parsed easily
    username     = var.db_username                 # the database admin username
    password     = var.db_password                 # the database admin password
    host         = aws_db_instance.main.address    # the RDS endpoint address — only known after RDS is created
    dbname       = var.db_name                     # the database name
    DATABASE_URL = "postgresql://${var.db_username}:${var.db_password}@${aws_db_instance.main.address}/${var.db_name}"  # full connection string — pulled directly by External Secrets Operator
    REDIS_HOST   = aws_elasticache_cluster.main.cache_nodes[0].address  # Redis endpoint — pulled directly by External Secrets Operator
  })
}
