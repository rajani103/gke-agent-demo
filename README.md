# GKE AI Agent Demo

A production-ready AI agent powered by **Google Gemini (Vertex AI)**, deployed on **GKE Autopilot** with autoscaling, health probes, and zero-downtime rolling updates.

## Architecture

```
┌─────────────┐     ┌──────────────────┐     ┌───────────────┐
│  Cloud Shell │────▶│  GKE Autopilot   │────▶│  Vertex AI    │
│  (client)    │     │  (3-10 pods)     │     │  Gemini Flash │
└─────────────┘     └──────────────────┘     └───────────────┘
                           │
                    LoadBalancer Service
                           │
                    HPA (CPU 50%)
```

## Features Demonstrated

| Feature | How |
|---------|-----|
| AI Agent | FastAPI + Gemini 2.0 Flash via Vertex AI |
| Containerized | Docker multi-stage, Cloud Build (no local Docker needed) |
| Autoscaling | HPA: 3 min → 10 max pods at 50% CPU |
| Health Probes | `/ready` (readiness) + `/health` (liveness) |
| Zero-Downtime | `maxUnavailable: 0` rolling update strategy |
| Workload Identity | GKE SA → GCP SA for secure Vertex AI access |

## Prerequisites

- A GCP project with billing enabled
- Access to [Google Cloud Shell](https://shell.cloud.google.com)

## Quick Start (Cloud Shell Only)

```bash
# 1. Open Cloud Shell and clone this repo
git clone <your-repo-url>
cd gke-agent-demo

# 2. Set your project
gcloud config set project YOUR_PROJECT_ID

# 3. Run the full setup (~8-10 minutes)
bash setup.sh
```

## Demo Script (During Tech Talk)

### Demo 1: Show Initial State (3 pods)
```bash
kubectl get pods -l app=ai-agent
kubectl get hpa
```

### Demo 2: AI Agent with Pod Identity
```bash
# Each response shows which pod handled it
curl -X POST http://<EXTERNAL_IP>/ask \
  -H "Content-Type: application/json" \
  -d '{"prompt": "What is Kubernetes in one sentence?"}'
```

### Demo 3: Autoscaling Under Load
```bash
# Terminal 1: Watch pods scale
watch -n 2 'kubectl get hpa; echo "---"; kubectl get pods -l app=ai-agent'

# Terminal 2: Generate load
bash load-test.sh
```

### Demo 4: Zero-Downtime Rolling Update
```bash
bash demo-rolling-update.sh
```

## Project Structure

```
gke-agent-demo/
├── app/
│   └── main.py              # FastAPI app with Gemini integration
├── k8s/
│   ├── deployment.yaml      # 3 replicas, probes, rolling update
│   ├── service.yaml         # LoadBalancer
│   ├── hpa.yaml             # Min 3, Max 10, CPU target 50%
│   └── service-account.yaml # Workload Identity binding
├── Dockerfile               # Python 3.12 slim
├── cloudbuild.yaml          # Cloud Build config
├── requirements.txt         # Python dependencies
├── setup.sh                 # One-command full setup
├── demo.sh                  # Live demo commands
├── demo-rolling-update.sh   # Zero-downtime update demo
└── load-test.sh             # Sustained load for HPA
```

## API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/` | GET | Service info + pod name |
| `/ask` | POST | Send prompt to Gemini, returns response + pod + latency |
| `/stress` | GET | CPU-intensive work (triggers HPA) |
| `/health` | GET | Liveness probe |
| `/ready` | GET | Readiness probe |

## Cleanup

```bash
# Delete the cluster (stops billing)
gcloud container clusters delete ai-agent-cluster --region=asia-south1 --quiet

# Delete the Artifact Registry repo
gcloud artifacts repositories delete ai-agent-repo --location=asia-south1 --quiet

# Delete the service account
gcloud iam service-accounts delete ai-agent-sa@$(gcloud config get-value project).iam.gserviceaccount.com --quiet
```

## Key Kubernetes Configs

**Rolling Update (zero-downtime):**
```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxUnavailable: 0  # Never take down existing pods
    maxSurge: 1        # Add 1 new pod at a time
```

**HPA (autoscaling):**
```yaml
minReplicas: 3
maxReplicas: 10
metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        averageUtilization: 50
```

**Probes:**
```yaml
readinessProbe:   # Don't send traffic until ready
  httpGet:
    path: /ready
    port: 8080
livenessProbe:    # Restart if unhealthy
  httpGet:
    path: /health
    port: 8080
```
