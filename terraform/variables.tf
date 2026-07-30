variable "aws_region" {
  description = "AWS region"   # the AWS region to deploy all resources into
  type        = string
  default     = "us-east-1"    # defaults to Ireland — change this if deploying elsewhere
}

variable "environment" {
  description = "Environment name (dev or prod)"  # controls naming and behaviour differences between environments
  type        = string
}

variable "db_username" {
  description = "RDS master username"  # the admin username for the PostgreSQL database
  type        = string
  sensitive   = true                   # marked sensitive so Terraform never prints this value in logs
}

variable "db_password" {
  description = "RDS master password"  # the admin password for the PostgreSQL database
  type        = string
  sensitive   = true                   # marked sensitive so Terraform never prints this value in logs
}

variable "db_name" {
  description = "Database name"  # the name of the database to create inside the RDS instance
  type        = string
  default     = "taskmanager"    # default database name used unless overridden in tfvars
}
