#!/bin/bash
# =============================================================================
# GKE AI Agent Demo - Zero-Downtime Rolling Update
# =============================================================================
# Demonstrates rolling update with maxUnavailable: 0
# Run this AFTER setup.sh has completed.
# =============================================================================

set -euo pipefail

export PROJECT_ID=$(gcloud config get-value project)
export REGION="asia-south1"
export REPO_NAME="ai-agent-repo"
export IMAGE_NAME="ai-agent"

EXTERNAL_IP=$(kubectl get svc ai-agent-service -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

echo "============================================"
echo "  DEMO: Zero-Downtime Rolling Update"
echo "============================================"
echo ""

# ─── Step 1: Start continuous requests in background ─────────────────────────
echo ">>> Starting continuous health checks (will show if any fail)..."
FAIL_COUNT=0
TOTAL_COUNT=0

# Run health checks in background
(
  while true; do
    RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" "http://$EXTERNAL_IP/health" 2>/dev/null)
    TOTAL_COUNT=$((TOTAL_COUNT + 1))
    if [ "$RESPONSE" != "200" ]; then
      FAIL_COUNT=$((FAIL_COUNT + 1))
      echo "  [FAIL] Request #$TOTAL_COUNT - HTTP $RESPONSE"
    fi
    sleep 0.5
  done
) &
HEALTH_PID=$!

# ─── Step 2: Build and deploy v2 ─────────────────────────────────────────────
echo ""
echo ">>> Building v2 image..."
export IMAGE_URI_V2="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}:v2"

gcloud builds submit \
  --tag=$IMAGE_URI_V2 \
  --region=$REGION \
  --project=$PROJECT_ID

echo ""
echo ">>> Triggering rolling update to v2..."
kubectl set image deployment/ai-agent ai-agent=$IMAGE_URI_V2

echo ""
echo ">>> Watching rollout status..."
kubectl rollout status deployment/ai-agent

# ─── Step 3: Stop health checks and report ───────────────────────────────────
sleep 5
kill $HEALTH_PID 2>/dev/null || true

echo ""
echo "============================================"
echo "  ROLLING UPDATE COMPLETE"
echo "============================================"
echo "  Failed requests during update: $FAIL_COUNT"
echo "  (should be 0 for zero-downtime)"
echo ""
echo ">>> Verify new pods:"
kubectl get pods -l app=ai-agent
echo ""
echo ">>> Verify response from v2:"
curl -s "http://$EXTERNAL_IP/" | python3 -m json.tool
