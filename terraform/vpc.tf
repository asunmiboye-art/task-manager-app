module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"  # use the official community VPC module from the Terraform registry
  version = "~> 5.0"                         # use any version in the 5.x range

  name = "task-manager-${var.environment}"   # VPC name includes the environment so dev and prod have separate VPCs
  cidr = "10.0.0.0/16"                       # the IP address range for the entire VPC — gives us 65,536 addresses

  azs             = ["${var.aws_region}a", "${var.aws_region}b"]  # deploy across 2 availability zones for high availability
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24"]               # private subnets for EKS nodes, RDS, and Redis — not internet-facing
  public_subnets  = ["10.0.101.0/24", "10.0.102.0/24"]           # public subnets for load balancers that need internet access

  enable_nat_gateway = true   # create a NAT gateway so private resources can reach the internet (e.g. pull Docker images)
  single_nat_gateway = true   # use one NAT gateway to save cost — fine for dev and small prod setups
  enable_dns_hostnames = true # allow AWS resources in the VPC to get DNS hostnames (required for RDS and EKS)

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"  # tells EKS to use these subnets for internal load balancers
  }

  public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"  # tells EKS to use these subnets for public-facing load balancers
  }

  tags = {
    Environment = var.environment   # tag all VPC resources with the environment name for easy filtering in AWS console
    Project     = "task-manager"    # tag all VPC resources with the project name
  }
}
