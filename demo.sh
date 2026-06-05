#!/bin/bash
# =============================================================================
# GKE AI Agent Demo - Live Demo Commands
# =============================================================================
# Run these commands during your tech talk to demonstrate each feature.
# =============================================================================

set -euo pipefail

EXTERNAL_IP=$(kubectl get svc ai-agent-service -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Service IP: http://$EXTERNAL_IP"
echo ""

# ─── Demo 1: Show 3 Pods Running ─────────────────────────────────────────────
echo "============================================"
echo "  DEMO 1: Initial State - 3 Pods"
echo "============================================"
echo ""
echo ">>> Pods:"
kubectl get pods -l app=ai-agent -o wide
echo ""
echo ">>> HPA:"
kubectl get hpa ai-agent-hpa
echo ""

# ─── Demo 2: AI Agent Responds with Pod Name ─────────────────────────────────
echo "============================================"
echo "  DEMO 2: AI Agent Request (shows pod name + latency)"
echo "============================================"
echo ""
echo ">>> Sending request to Gemini..."
curl -s -X POST "http://$EXTERNAL_IP/ask" \
  -H "Content-Type: application/json" \
  -d '{"prompt": "Explain Kubernetes autoscaling in exactly 2 sentences."}' | python3 -m json.tool
echo ""

# Hit it 5 times to show load balancing across pods
echo ">>> Load balancing across pods (5 requests):"
for i in $(seq 1 5); do
  POD=$(curl -s "http://$EXTERNAL_IP/" | python3 -c "import sys,json; print(json.load(sys.stdin)['pod'])")
  echo "  Request $i → $POD"
done
echo ""

# ─── Demo 3: Trigger Autoscaling ─────────────────────────────────────────────
echo "============================================"
echo "  DEMO 3: Trigger HPA Autoscaling (3 → 10 pods)"
echo "============================================"
echo ""
echo ">>> Starting load test (60 concurrent requests to /stress)..."
echo ">>> Watch scaling in another terminal:"
echo ">>>   watch -n 2 'kubectl get hpa; echo; kubectl get pods -l app=ai-agent'"
echo ""

# Generate sustained CPU load
for i in $(seq 1 60); do
  curl -s "http://$EXTERNAL_IP/stress" > /dev/null &
done

echo ">>> 60 background requests launched."
echo ">>> Wait 60-90 seconds for HPA to scale up..."
echo ""
echo ">>> Run this to watch:"
echo ">>>   watch -n 2 'kubectl get pods -l app=ai-agent | wc -l; kubectl get hpa'"
echo ""
wait
