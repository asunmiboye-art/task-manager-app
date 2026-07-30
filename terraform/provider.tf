terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"  # official AWS provider from the Terraform registry
      version = "~> 5.0"         # use any version in the 5.x range — allows minor updates but not breaking changes
    }
  }

  backend "s3" {
    bucket = "task-manager-tfstate"  # S3 bucket where the Terraform state file is stored — must be created manually first
    key    = "terraform.tfstate"     # the filename/path of the state file inside the bucket
    region = "us-east-1"             # the region where the S3 bucket lives
  }
}

provider "aws" {
  region = var.aws_region  # use the region defined in variables.tf — defaults to eu-west-1
}
