# ECR repository to store the backend Docker images
resource "aws_ecr_repository" "backend" {
  name                 = "task-manager-backend"  # repository name — GitHub Actions pushes backend images here
  image_tag_mutability = "MUTABLE"               # allows overwriting image tags like "latest" — fine for this project

  image_scanning_configuration {
    scan_on_push = true  # automatically scan every pushed image for known security vulnerabilities
  }
}

# ECR repository to store the frontend Docker images
resource "aws_ecr_repository" "frontend" {
  name                 = "task-manager-frontend"  # repository name — GitHub Actions pushes frontend images here
  image_tag_mutability = "MUTABLE"                # allows overwriting image tags like "latest"

  image_scanning_configuration {
    scan_on_push = true  # automatically scan every pushed image for known security vulnerabilities
  }
}
