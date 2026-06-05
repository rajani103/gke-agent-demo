#!/bin/bash
# =============================================================================
# GKE AI Agent Demo - Complete Setup Script for Google Cloud Shell
# =============================================================================
# Run this entire script from Cloud Shell after cloning the repo.
# Usage: bash setup.sh
# =============================================================================

set -euo pipefail

# ─── Configuration ───────────────────────────────────────────────────────────
export PROJECT_ID=$(gcloud config get-value project)
export REGION="asia-south1"
export CLUSTER_NAME="ai-agent-cluster"
export REPO_NAME="ai-agent-repo"
export IMAGE_NAME="ai-agent"
export SA_NAME="ai-agent-sa"
export KSA_NAME="ai-agent-ksa"

echo "============================================"
echo "  GKE AI Agent Demo Setup"
echo "============================================"
echo "Project:  $PROJECT_ID"
echo "Region:   $REGION"
echo "Cluster:  $CLUSTER_NAME"
echo "============================================"

# ─── Step 1: Enable APIs ─────────────────────────────────────────────────────
echo ""
echo ">>> Step 1: Enabling required APIs..."
gcloud services enable \
  container.googleapis.com \
  artifactregistry.googleapis.com \
  cloudbuild.googleapis.com \
  aiplatform.googleapis.com \
  --project=$PROJECT_ID

echo "✓ APIs enabled"

# ─── Step 2: Create Artifact Registry Repository ─────────────────────────────
echo ""
echo ">>> Step 2: Creating Artifact Registry repository..."
gcloud artifacts repositories create $REPO_NAME \
  --repository-format=docker \
  --location=$REGION \
  --description="AI Agent Docker images" \
  --project=$PROJECT_ID \
  2>/dev/null || echo "  (repository already exists)"

echo "✓ Artifact Registry ready"

# ─── Step 3: Build Container Image with Cloud Build ──────────────────────────
echo ""
echo ">>> Step 3: Building container image with Cloud Build..."
export IMAGE_URI="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}:v1"

gcloud builds submit \
  --tag=$IMAGE_URI \
  --region=$REGION \
  --project=$PROJECT_ID

echo "✓ Image built: $IMAGE_URI"

# ─── Step 4: Create GKE Autopilot Cluster ────────────────────────────────────
echo ""
echo ">>> Step 4: Creating GKE Autopilot cluster (this takes ~5 minutes)..."
gcloud container clusters create-auto $CLUSTER_NAME \
  --region=$REGION \
  --project=$PROJECT_ID \
  2>/dev/null || echo "  (cluster already exists)"

echo "✓ Cluster created"

# ─── Step 5: Get Cluster Credentials ─────────────────────────────────────────
echo ""
echo ">>> Step 5: Getting cluster credentials..."
gcloud container clusters get-credentials $CLUSTER_NAME \
  --region=$REGION \
  --project=$PROJECT_ID

echo "✓ kubectl configured"

# ─── Step 6: Create GCP Service Account & Workload Identity ──────────────────
echo ""
echo ">>> Step 6: Setting up Workload Identity..."

# Create GCP service account
gcloud iam service-accounts create $SA_NAME \
  --display-name="AI Agent Service Account" \
  --project=$PROJECT_ID \
  2>/dev/null || echo "  (service account already exists)"

# Grant Vertex AI access
gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
  --role="roles/aiplatform.user" \
  --condition=None \
  --quiet

# Allow Kubernetes SA to impersonate GCP SA
gcloud iam service-accounts add-iam-policy-binding \
  ${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com \
  --role="roles/iam.workloadIdentityUser" \
  --member="serviceAccount:${PROJECT_ID}.svc.id.goog[default/${KSA_NAME}]" \
  --project=$PROJECT_ID \
  --quiet

echo "✓ Workload Identity configured"

# ─── Step 7: Deploy to GKE ───────────────────────────────────────────────────
echo ""
echo ">>> Step 7: Deploying to GKE..."

# Replace placeholders in manifests
sed -i "s|IMAGE_PLACEHOLDER|${IMAGE_URI}|g" k8s/deployment.yaml
sed -i "s|PROJECT_PLACEHOLDER|${PROJECT_ID}|g" k8s/deployment.yaml
sed -i "s|PROJECT_PLACEHOLDER|${PROJECT_ID}|g" k8s/service-account.yaml

# Apply manifests
kubectl apply -f k8s/service-account.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/hpa.yaml

echo "✓ Manifests applied"

# ─── Step 8: Wait for Deployment ─────────────────────────────────────────────
echo ""
echo ">>> Step 8: Waiting for pods to be ready..."
kubectl rollout status deployment/ai-agent --timeout=120s

echo ""
echo ">>> Waiting for external IP (can take 1-2 minutes)..."
while true; do
  EXTERNAL_IP=$(kubectl get svc ai-agent-service -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
  if [ -n "$EXTERNAL_IP" ]; then
    break
  fi
  echo "  waiting..."
  sleep 10
done

echo ""
echo "============================================"
echo "  DEPLOYMENT COMPLETE!"
echo "============================================"
echo "External IP: http://$EXTERNAL_IP"
echo ""
echo "Test commands:"
echo "  curl http://$EXTERNAL_IP/"
echo "  curl -X POST http://$EXTERNAL_IP/ask -H 'Content-Type: application/json' -d '{\"prompt\": \"What is Kubernetes in one line?\"}'"
echo "  kubectl get pods"
echo "  kubectl get hpa"
echo "============================================"
