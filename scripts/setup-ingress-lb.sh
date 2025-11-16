#!/bin/bash

# Script to configure NGINX Ingress with LoadBalancer

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR/.."

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}Configuring NGINX Ingress with LoadBalancer...${NC}"
echo ""

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}Error: kubectl is not installed${NC}"
    exit 1
fi

# Check if we can connect to the cluster
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}Error: Cannot connect to Kubernetes cluster${NC}"
    exit 1
fi

# Check if ingress-nginx is installed
if ! kubectl get namespace ingress-nginx &> /dev/null; then
    echo -e "${RED}Error: NGINX Ingress Controller not installed${NC}"
    echo "Run: ./scripts/install-nginx-ingress.sh first"
    exit 1
fi

echo -e "${GREEN}Updating NGINX Ingress service to use LoadBalancer...${NC}"

# Patch the service to use LoadBalancer type
kubectl patch svc ingress-nginx-controller -n ingress-nginx \
  -p '{"spec":{"type":"LoadBalancer"}}'

echo ""
echo -e "${GREEN}Waiting for LoadBalancer IP to be assigned...${NC}"
echo "This may take a minute..."

# Wait for external IP
TIMEOUT=300
ELAPSED=0
while [ $ELAPSED -lt $TIMEOUT ]; do
    EXTERNAL_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
    if [ ! -z "$EXTERNAL_IP" ]; then
        break
    fi
    sleep 5
    ELAPSED=$((ELAPSED + 5))
    echo -n "."
done
echo ""

if [ -z "$EXTERNAL_IP" ]; then
    echo -e "${YELLOW}Warning: LoadBalancer IP not assigned yet.${NC}"
    echo "Check status: kubectl get svc -n ingress-nginx ingress-nginx-controller"
else
    echo ""
    echo -e "${GREEN}✓ LoadBalancer IP assigned: $EXTERNAL_IP${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Point your DNS record to this IP:"
    echo "   yourdomain.com  A  $EXTERNAL_IP"
    echo ""
    echo "2. Create an Ingress resource for your application"
    echo "   See: examples/ingress-example.yaml"
fi

echo ""
echo "Service details:"
kubectl get svc -n ingress-nginx ingress-nginx-controller

