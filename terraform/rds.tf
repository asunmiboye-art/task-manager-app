# tells RDS which subnets it is allowed to be placed in
resource "aws_db_subnet_group" "main" {
  name       = "task-manager-${var.environment}"   # subnet group name includes environment to keep dev and prod separate
  subnet_ids = module.vpc.private_subnets          # place RDS in private subnets so it is never directly accessible from the internet
}

# firewall rules that control what traffic can reach the RDS instance
resource "aws_security_group" "rds" {
  name   = "task-manager-rds-${var.environment}"  # security group name includes environment
  vpc_id = module.vpc.vpc_id                      # attach this security group to our VPC

  ingress {
    from_port   = 5432          # PostgreSQL default port
    to_port     = 5432          # PostgreSQL default port
    protocol    = "tcp"         # TCP protocol
    cidr_blocks = ["10.0.0.0/8"]  # only allow connections from within the private network — blocks all public access
  }
}

# the actual PostgreSQL database instance on AWS RDS
resource "aws_db_instance" "main" {
  identifier        = "task-manager-${var.environment}"  # unique name for this RDS instance in AWS
  engine            = "postgres"                         # use PostgreSQL as the database engine
  engine_version    = "15"                               # PostgreSQL version 15
  instance_class    = "db.t3.micro"                      # smallest RDS instance — cheap and sufficient for this project
  allocated_storage = 20                                 # 20GB of storage for the database

  db_name  = var.db_name      # the database name to create inside the instance
  username = var.db_username  # the admin username — comes from variables, never hardcoded
  password = var.db_password  # the admin password — comes from variables, never hardcoded

  db_subnet_group_name   = aws_db_subnet_group.main.name     # use the subnet group defined above
  vpc_security_group_ids = [aws_security_group.rds.id]       # apply the firewall rules defined above

  skip_final_snapshot = true                                          # don't create a snapshot when destroying — fine for dev/test
  multi_az            = var.environment == "prod" ? true : false      # enable multi-AZ in prod for high availability, disabled in dev to save cost

  tags = {
    Environment = var.environment  # tag the instance with the environment name
  }
}
