#!/bin/bash
# =============================================================================
# GKE AI Agent Demo - Sustained Load Test for HPA Scaling
# =============================================================================
# Generates sustained CPU load to trigger scaling from 3 to 10 pods.
# Run in one Cloud Shell tab, watch pods in another.
# =============================================================================

set -euo pipefail

EXTERNAL_IP=$(kubectl get svc ai-agent-service -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

echo "============================================"
echo "  Sustained Load Test"
echo "============================================"
echo "Target: http://$EXTERNAL_IP/stress"
echo ""
echo "Open another Cloud Shell tab and run:"
echo "  watch -n 2 'kubectl get hpa; echo \"---\"; kubectl get pods -l app=ai-agent'"
echo ""
echo "Press Ctrl+C to stop the load test."
echo "============================================"
echo ""

REQUEST_COUNT=0

while true; do
  # Send 20 concurrent requests every 2 seconds
  for i in $(seq 1 20); do
    curl -s "http://$EXTERNAL_IP/stress" > /dev/null &
  done
  REQUEST_COUNT=$((REQUEST_COUNT + 20))
  echo "[$(date +%H:%M:%S)] Sent $REQUEST_COUNT total requests..."
  sleep 2
done
