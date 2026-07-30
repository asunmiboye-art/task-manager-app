# tells ElastiCache which subnets the Redis cluster is allowed to be placed in
resource "aws_elasticache_subnet_group" "main" {
  name       = "task-manager-${var.environment}"  # subnet group name includes environment to keep dev and prod separate
  subnet_ids = module.vpc.private_subnets         # place Redis in private subnets so it is never directly accessible from the internet
}

# firewall rules that control what traffic can reach the Redis cluster
resource "aws_security_group" "redis" {
  name   = "task-manager-redis-${var.environment}"  # security group name includes environment
  vpc_id = module.vpc.vpc_id                        # attach this security group to our VPC

  ingress {
    from_port   = 6379            # Redis default port
    to_port     = 6379            # Redis default port
    protocol    = "tcp"           # TCP protocol
    cidr_blocks = ["10.0.0.0/8"]  # only allow connections from within the private network — blocks all public access
  }
}

# the actual Redis cluster on AWS ElastiCache
resource "aws_elasticache_cluster" "main" {
  cluster_id           = "task-manager-${var.environment}"  # unique name for this Redis cluster in AWS
  engine               = "redis"                            # use Redis as the caching engine (not Memcached)
  node_type            = "cache.t3.micro"                   # smallest ElastiCache instance — cheap and sufficient for this project
  num_cache_nodes      = 1                                  # single Redis node — no replication needed for this project
  parameter_group_name = "default.redis7"                   # use the default Redis 7 configuration settings
  port                 = 6379                               # Redis listens on this port

  subnet_group_name  = aws_elasticache_subnet_group.main.name  # use the subnet group defined above
  security_group_ids = [aws_security_group.redis.id]           # apply the firewall rules defined above

  tags = {
    Environment = var.environment  # tag the cluster with the environment name
  }
}
