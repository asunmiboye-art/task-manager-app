# Task Manager App

A production-ready, cloud-native task management application built on AWS. This project demonstrates a full DevOps lifecycle — from application code to infrastructure provisioning, container orchestration, GitOps-based deployment, caching, and observability.

---

## Table of Contents

- [Application Overview](#application-overview)
- [Architecture Design](#architecture-design)
- [Networking Design](#networking-design)
- [Data Flow](#data-flow)
- [Infrastructure Components](#infrastructure-components)
- [Security Model](#security-model)
- [Observability Stack](#observability-stack)
- [CI/CD Pipeline](#cicd-pipeline)
- [Deployment Guide](#deployment-guide)
- [Operations](#operations)

---

## Application Overview

The Task Manager is a full-stack web application that allows users to create, complete, and delete tasks. It is designed to be simple in functionality but production-grade in infrastructure — making it an ideal project for demonstrating real-world DevOps and cloud engineering skills.

**What the app does:**
- Create a task with a title
- Mark a task as done or not done
- Delete a task
- All changes are persisted to a PostgreSQL database
- Frequently read data is served from a Redis cache to reduce database load

**Tech Stack:**

| Layer | Technology |
|---|---|
| Frontend | HTML, JavaScript, Nginx |
| Backend | Python, Flask, Gunicorn |
| Database | PostgreSQL on AWS RDS |
| Cache | Redis on AWS ElastiCache |
| Container Registry | AWS ECR |
| Container Orchestration | AWS EKS (Kubernetes) |
| Infrastructure as Code | Terraform |
| Package Manager (K8s) | Helm |
| GitOps | ArgoCD |
| CI/CD | GitHub Actions |
| Secrets Management | AWS Secrets Manager |
| Observability | AWS CloudWatch |

---

## Architecture Design

```
                        ┌─────────────────────────────────────────┐
                        │              AWS Cloud                   │
                        │                                          │
   User Browser ───────▶│  Load Balancer (Nginx Ingress)          │
                        │         │                                │
                        │         ▼                                │
                        │  ┌─────────────┐   ┌─────────────┐     │
                        │  │  Frontend   │   │   Backend   │     │
                        │  │  (Nginx)    │──▶│   (Flask)   │     │
                        │  │  2 Pods     │   │   2 Pods    │     │
                        │  └─────────────┘   └──────┬──────┘     │
                        │                           │             │
                        │              ┌────────────┼──────────┐  │
                        │              ▼            ▼          │  │
                        │       ┌────────────┐ ┌──────────┐   │  │
                        │       │   Redis    │ │PostgreSQL│   │  │
                        │       │ElastiCache │ │  (RDS)   │   │  │
                        │       └────────────┘ └──────────┘   │  │
                        │                                      │  │
                        │              EKS Cluster             │  │
                        └─────────────────────────────────────────┘
```

The application follows a three-tier architecture:
- **Presentation tier** — Nginx serves the static HTML/JS frontend
- **Application tier** — Flask handles all business logic and API requests
- **Data tier** — PostgreSQL stores all task data permanently, Redis caches read results

Both the frontend and backend run as separate Kubernetes Deployments with 2 replicas each, ensuring no single point of failure at the application layer.

---

## Networking Design

The entire application runs inside a custom AWS VPC with strict network separation:

```
VPC: 10.0.0.0/16
│
├── Public Subnets (10.0.101.0/24, 10.0.102.0/24)
│   └── Load Balancer (internet-facing)
│   └── NAT Gateway (outbound internet for private resources)
│
└── Private Subnets (10.0.1.0/24, 10.0.2.0/24)
    └── EKS Worker Nodes
    └── RDS PostgreSQL
    └── ElastiCache Redis
```

**Key networking decisions:**

- All application workloads (EKS nodes, RDS, Redis) live in **private subnets** — they have no public IP addresses and cannot be reached directly from the internet
- The **NAT Gateway** in the public subnet allows private resources to make outbound calls (e.g. pulling Docker images from ECR) without being exposed inbound
- The **Load Balancer** is the only resource in the public subnet — it is the single entry point for all user traffic
- Resources are spread across **2 Availability Zones** so if one AWS data centre has an issue, the other keeps the app running
- **Security Groups** act as per-resource firewalls:
  - RDS only accepts connections on port 5432 from within the VPC
  - Redis only accepts connections on port 6379 from within the VPC
  - No resource accepts traffic from the public internet directly

---

## Data Flow

### Read Request (GET /tasks)

```
1. User opens the app in their browser
2. Browser sends GET /api/tasks to the Nginx Ingress
3. Ingress routes the request to the Flask backend pod
4. Flask checks Redis for a cached copy of the tasks list
5a. Cache HIT  → Flask returns the cached data immediately (no database call)
5b. Cache MISS → Flask queries PostgreSQL, stores result in Redis for 60 seconds, returns data
6. Browser renders the task list
```

### Write Request (POST / PUT / DELETE)

```
1. User creates, updates, or deletes a task
2. Browser sends the request to the Nginx Ingress
3. Ingress routes the request to the Flask backend pod
4. Flask writes the change to PostgreSQL
5. Flask deletes the cached tasks list from Redis (cache invalidation)
6. Next GET request will fetch fresh data from PostgreSQL and re-cache it
```

This pattern ensures users always see up-to-date data after any write operation, while still benefiting from caching on reads.

---

## Infrastructure Components

All infrastructure is provisioned with Terraform and organised into separate files by concern:

| File | What it creates |
|---|---|
| `provider.tf` | AWS provider configuration, S3 remote state backend |
| `vpc.tf` | VPC, public/private subnets, NAT Gateway, Internet Gateway |
| `main.tf` | EKS cluster with managed node group (t3.small, 1-3 nodes) |
| `rds.tf` | PostgreSQL 15 on RDS (db.t3.micro, 20GB, multi-AZ in prod) |
| `elasticache.tf` | Redis 7 on ElastiCache (cache.t3.micro, single node) |
| `ecr.tf` | Two ECR repositories — one for backend, one for frontend |
| `secrets.tf` | AWS Secrets Manager secret storing DB credentials and endpoint |
| `cloudwatch.tf` | CloudWatch log group and CPU alarms for RDS and Redis |
| `outputs.tf` | Exports cluster name, endpoints, and ECR URLs after apply |
| `variables.tf` | Input variables for environment, region, and DB credentials |

**Two environments are supported:**

| Setting | Dev | Prod |
|---|---|---|
| RDS Multi-AZ | No | Yes |
| Config file | `terraform/env/dev/terraform.tfvars` | `terraform/env/prod/terraform.tfvars` |

---

## Security Model

Security is applied at every layer of the stack:

**Network Security**
- All application resources are in private subnets with no public IP addresses
- Security groups restrict database and cache access to VPC-internal traffic only
- The only public entry point is the load balancer

**Secrets Management**
- Database credentials are never hardcoded anywhere in the codebase
- Credentials are passed as Terraform variables (marked `sensitive = true`) and stored in AWS Secrets Manager
- The application reads connection details from environment variables injected at runtime

**Container Security**
- ECR repositories have `scan_on_push = true` — every image is automatically scanned for known CVEs on push
- The backend container runs as a non-root process via Gunicorn

**Kubernetes Security**
- ArgoCD `selfHeal = true` ensures no manual changes can persist in the cluster — everything must go through Git
- ArgoCD `prune = true` ensures resources removed from Git are also removed from the cluster

**Terraform State**
- State is stored remotely in an S3 bucket — never on a local machine
- This prevents state file loss and allows team collaboration

---

## Observability Stack

**Logging**
- A CloudWatch Log Group (`/task-manager/{environment}/backend`) collects backend application logs
- Logs are retained for 7 days to control storage costs

**Metrics and Alarms**
Two CloudWatch alarms are configured:

| Alarm | Metric | Threshold | Action |
|---|---|---|---|
| `rds-cpu` | RDS CPUUtilization | > 80% for 2 periods | Triggers alarm |
| `redis-cpu` | ElastiCache CPUUtilization | > 80% for 2 periods | Triggers alarm |

Both alarms evaluate every 2 minutes. If CPU stays above 80% for two consecutive checks, the alarm fires — giving early warning before the database or cache becomes a bottleneck.

**Health Checks**
- The Flask backend exposes a `/health` endpoint that returns `{"status": "ok"}`
- Kubernetes uses this as a liveness probe — if the pod stops responding, Kubernetes automatically restarts it

---

## CI/CD Pipeline

The pipeline is fully automated using GitHub Actions and ArgoCD following the GitOps pattern:

```
Developer pushes to main
        │
        ▼
GitHub Actions triggered
        │
        ├── Checkout code
        ├── Authenticate to AWS
        ├── Login to ECR
        ├── Build backend Docker image → push to ECR (tagged with git SHA)
        ├── Build frontend Docker image → push to ECR (tagged with git SHA)
        ├── Update helm/values.yaml with new image tags
        └── Commit and push values.yaml back to GitHub
                │
                ▼
        ArgoCD detects change in Git
                │
                ▼
        ArgoCD syncs Helm chart to EKS cluster
                │
                ▼
        New pods deployed with updated images
```

**Why GitOps?**
- Git is the single source of truth for what is running in the cluster
- Every deployment is traceable to a specific commit
- Rolling back is as simple as reverting a commit in Git
- ArgoCD automatically heals the cluster if someone makes manual changes

**GitHub Secrets required:**

| Secret | Description |
|---|---|
| `AWS_ACCESS_KEY_ID` | AWS IAM access key with ECR push permissions |
| `AWS_SECRET_ACCESS_KEY` | AWS IAM secret key |

---

## Deployment Guide

### Prerequisites

- AWS CLI configured with appropriate permissions
- Terraform >= 1.5 installed
- kubectl installed
- Helm >= 3 installed
- ArgoCD CLI installed (optional)
- Git Bash or any Unix-like terminal

### Step 1 — Create the Terraform S3 state bucket

Before running Terraform, manually create the S3 bucket for remote state:

```bash
aws s3api create-bucket \
  --bucket task-manager-tfstate \
  --region us-east-1
```

### Step 2 — Provision infrastructure with Terraform

```bash
cd terraform

# initialise Terraform and download providers
terraform init

# deploy the dev environment
terraform apply -var-file=env/dev/terraform.tfvars \
  -var="db_username=<your_db_username>" \
  -var="db_password=<your_db_password>"
```

After apply completes, note the outputs:
```bash
terraform output eks_cluster_name
terraform output redis_endpoint
terraform output -raw rds_endpoint
```

### Step 3 — Configure kubectl to connect to EKS

```bash
aws eks update-kubeconfig \
  --region us-east-1 \
  --name task-manager-dev
```

### Step 4 — Install ArgoCD on the cluster

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

### Step 5 — Update Helm values with real endpoints

Open `helm/values.yaml` and fill in the values from Terraform outputs:

```yaml
backend:
  env:
    DATABASE_URL: "postgresql://<db_username>:<db_password>@<rds_endpoint>/taskmanager"
    REDIS_HOST: "<redis_endpoint>"
```

### Step 6 — Apply the ArgoCD Application

```bash
kubectl apply -f argocd-app.yaml
```

ArgoCD will now watch the GitHub repository and automatically deploy any changes pushed to the `main` branch.

### Step 7 — Set GitHub Actions secrets

In your GitHub repository go to `Settings → Secrets and variables → Actions` and add:
- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`

Push any change to `main` to trigger the first pipeline run.

---

## Operations

### Checking running pods

```bash
kubectl get pods -n task-manager
```

### Viewing backend logs

```bash
kubectl logs -n task-manager -l app=backend --tail=100
```

### Restarting the backend

```bash
kubectl rollout restart deployment/backend -n task-manager
```

### Rolling back a deployment

Revert the last commit to `helm/values.yaml` in Git — ArgoCD will automatically detect the change and roll back the cluster to the previous image tag:

```bash
git revert HEAD
git push
```

### Scaling the backend manually

```bash
kubectl scale deployment/backend --replicas=3 -n task-manager
```

### Destroying infrastructure

```bash
cd terraform
terraform destroy -var-file=env/dev/terraform.tfvars \
  -var="db_username=<your_db_username>" \
  -var="db_password=<your_db_password>"
```

> **Note:** This will permanently delete all resources including the database. Make sure to back up any data before destroying.

### Environment promotion (dev → prod)

```bash
terraform apply -var-file=env/prod/terraform.tfvars \
  -var="db_username=<your_db_username>" \
  -var="db_password=<your_db_password>"
```

---

## Project Structure

```
task-manager-app/
├── .github/
│   └── workflows/
│       └── deploy.yml          # GitHub Actions CI/CD pipeline
├── app/
│   ├── backend/
│   │   ├── app.py              # Flask API with Redis caching
│   │   ├── requirements.txt    # Python dependencies
│   │   └── Dockerfile          # Backend container definition
│   └── frontend/
│       ├── index.html          # Single page frontend
│       ├── nginx.conf          # Nginx config with API proxy
│       └── Dockerfile          # Frontend container definition
├── terraform/
│   ├── provider.tf             # AWS provider and S3 backend
│   ├── variables.tf            # Input variable definitions
│   ├── vpc.tf                  # VPC, subnets, NAT Gateway
│   ├── main.tf                 # EKS cluster
│   ├── rds.tf                  # PostgreSQL on RDS
│   ├── elasticache.tf          # Redis on ElastiCache
│   ├── ecr.tf                  # Container registries
│   ├── secrets.tf              # AWS Secrets Manager
│   ├── cloudwatch.tf           # Logs and alarms
│   ├── outputs.tf              # Terraform outputs
│   └── env/
│       ├── dev/terraform.tfvars
│       └── prod/terraform.tfvars
├── helm/
│   ├── Chart.yaml              # Helm chart metadata
│   ├── values.yaml             # Configurable values
│   └── templates/
│       ├── backend.yaml        # Backend Deployment and Service
│       └── frontend.yaml       # Frontend Deployment, Service, Ingress
├── argocd-app.yaml             # ArgoCD Application definition
└── README.md
```

---

*Built by [asunmiboye-art](https://github.com/asunmiboye-art)*
