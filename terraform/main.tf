module "eks" {
  source  = "terraform-aws-modules/eks/aws"  # use the official community EKS module from the Terraform registry
  version = "~> 20.0"                        # use any version in the 20.x range

  cluster_name    = "task-manager-${var.environment}"  # EKS cluster name includes environment so dev and prod are separate
  cluster_version = "1.29"                             # Kubernetes version to run on the cluster

  vpc_id     = module.vpc.vpc_id           # place the cluster inside the VPC created in vpc.tf
  subnet_ids = module.vpc.private_subnets  # run worker nodes in private subnets so they are not directly internet-facing

  eks_managed_node_groups = {
    default = {
      instance_types = ["t3.small"]  # small instance type — cheap and sufficient for this project
      min_size       = 1             # minimum 1 node — cluster never scales below this
      max_size       = 3             # maximum 3 nodes — cluster can scale up to this under load
      desired_size   = 2             # start with 2 nodes for basic availability
    }
  }

  tags = {
    Environment = var.environment  # tag the cluster with the environment name
    Project     = "task-manager"   # tag the cluster with the project name
  }
}
