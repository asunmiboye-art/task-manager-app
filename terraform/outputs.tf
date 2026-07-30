# outputs the VPC ID — useful for referencing in other Terraform configs or for debugging
output "vpc_id" {
  value = module.vpc.vpc_id  # pulled from the VPC module created in vpc.tf
}

# outputs the EKS cluster name — needed to configure kubectl to connect to the cluster
output "eks_cluster_name" {
  value = module.eks.cluster_name  # pulled from the EKS module created in main.tf
}

# outputs the RDS database hostname — used to build the DATABASE_URL connection string
output "rds_endpoint" {
  value     = aws_db_instance.main.address  # the hostname AWS assigns to the RDS instance
  sensitive = true                          # marked sensitive so Terraform doesn't print it in plain text in logs
}

# outputs the Redis hostname — used to set the REDIS_HOST environment variable in the backend
output "redis_endpoint" {
  value = aws_elasticache_cluster.main.cache_nodes[0].address  # address of the first (and only) Redis node
}

# outputs the full ECR URL for the backend image — used in GitHub Actions to push images
output "backend_ecr_url" {
  value = aws_ecr_repository.backend.repository_url  # full URL like <account>.dkr.ecr.<region>.amazonaws.com/task-manager-backend
}

# outputs the full ECR URL for the frontend image — used in GitHub Actions to push images
output "frontend_ecr_url" {
  value = aws_ecr_repository.frontend.repository_url  # full URL like <account>.dkr.ecr.<region>.amazonaws.com/task-manager-frontend
}
