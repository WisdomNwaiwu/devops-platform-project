# DevOps Platform Project

![CI](https://github.com/WisdomNwaiwu/devops-platform-project/actions/workflows/ci.yml/badge.svg)

A small containerized PHP API with PostgreSQL, built step by step to learn Kubernetes, infrastructure as code with Terraform, AWS, and monitoring with Prometheus and Grafana. It builds on an existing Docker and CI/CD foundation. Kubernetes runs locally for free, and the AWS stage will stay within the free tier.

## Status

| Area | Status |
|---|---|
| PHP API + PostgreSQL with Docker Compose | Done |
| Foundation: CI pipeline (Gitleaks, Trivy, smoke test, push to GHCR) | Done |
| Kubernetes on a local kind cluster (Namespace, ConfigMap, Secret, Deployments, Services) | Done |
| Readiness probe for PostgreSQL | Done |
| Persistent storage for PostgreSQL | Done |
| Terraform basics against the local cluster (plan, apply, state, drift) | Done |
| Terraform for AWS infrastructure | Next |
| AWS deployment (staying within the free tier) | Planned |
| Prometheus + Grafana monitoring | Planned |

## Architecture

```
Docker Compose:   backend container  ->  PostgreSQL container

Kubernetes (kind), namespace "platform":

  kubectl port-forward
          |
  Service "backend" (80) -> backend pod (8080)
                                 |  DB_HOST=postgres
  Service "postgres" (5432) -> PostgreSQL pod (5432)

  Settings: ConfigMap "app-config" + Secret "app-secret"
  Seed data: ConfigMap "postgres-init" (init.sql)
```

## API

| Endpoint | Returns |
|---|---|
| `GET /health` | `{"status":"ok"}` |
| `GET /users` | users read from PostgreSQL |

## Repository layout

```
app/public/index.php     the API
db/init.sql              creates the users table and seeds 3 rows
Dockerfile               PHP 8.3 image
docker-compose.yml       backend + PostgreSQL
.env.example             template for local settings
k8s/                     Kubernetes manifests
terraform/               Terraform config (practice resources in the local cluster)
.github/workflows/ci.yml CI pipeline
```

## Run with Docker Compose

```bash
cp .env.example .env
docker compose up --build
curl localhost:8080/health
curl localhost:8080/users
```

## Run on Kubernetes (kind)

Requires Docker Desktop, `kind` and `kubectl`.

```bash
kind create cluster --name devops-lab

# build the image locally and load it into the cluster node
docker build -t devops-platform-project:local .
kind load docker-image devops-platform-project:local --name devops-lab

# namespace and settings
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml

# the password is created from the command line so it is never committed (demo value, use your own)
kubectl create secret generic app-secret --namespace platform --from-literal=DB_PASSWORD=change-me

# seed data for PostgreSQL
kubectl create configmap postgres-init --namespace platform --from-file=init.sql=db/init.sql

# storage for PostgreSQL, then the database, then the backend
kubectl apply -f k8s/postgres-pvc.yaml
kubectl apply -f k8s/postgres-deployment.yaml
kubectl apply -f k8s/postgres-service.yaml
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml

kubectl get pods -n platform
```

Reach the API from your machine:

```bash
kubectl port-forward -n platform service/backend 8080:80
curl localhost:8080/health
curl localhost:8080/users
```

## Terraform

Requires Terraform and the kind cluster from above running. This creates a `sandbox` namespace with a ConfigMap in it, and doesn't touch the `platform` namespace.

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

Remove it again with `terraform destroy`.

## CI pipeline

On every push and pull request:

1. **Gitleaks** scans the repository history for secrets.
2. The image is built and scanned with **Trivy**, which fails on fixable CRITICAL vulnerabilities.
3. A smoke test starts the stack with Docker Compose and checks both endpoints.
4. On `main` only, the image is pushed to GitHub Container Registry, tagged `latest` and with the commit SHA.

Notes:
- The image published by CI is built on GitHub's amd64 runners. The Kubernetes steps above build the image locally so it matches your machine.
- `trivy-action` is pinned to `v0.35.0` after its earlier version tags were removed following a supply-chain compromise in March 2026. Pinning all actions to commit SHAs is on the to-do list.

## Known limitations

- PostgreSQL's data lives on a disk inside the kind node, so it survives pod replacement but not deleting the cluster.
- The Postgres Deployment uses the Recreate strategy, so there is a short downtime during updates. A production setup would use a StatefulSet, replicas or a managed database such as AWS RDS.
- A Kubernetes Secret is base64-encoded, not encrypted. Real setups need access control and a tool such as Sealed Secrets or a cloud secret manager.
- It is a single-node local cluster for learning, not a production setup.
- Terraform state is stored locally and is not committed to Git. A team would keep it in a remote backend with locking, such as an S3 bucket.
