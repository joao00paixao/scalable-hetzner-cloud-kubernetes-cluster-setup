#!/bin/bash

# Script to install NGINX Ingress Controller on K3s cluster

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}Installing NGINX Ingress Controller...${NC}"
echo ""

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}Error: kubectl is not installed or not in PATH${NC}"
    exit 1
fi

# Check if we can connect to the cluster
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}Error: Cannot connect to Kubernetes cluster${NC}"
    echo "Make sure your kubeconfig is set up correctly."
    echo "Run: ./scripts/setup-kubeconfig.sh"
    exit 1
fi

echo "Current context: $(kubectl config current-context)"
echo ""

# NGINX Ingress Controller version
INGRESS_VERSION="v1.11.3"

echo -e "${GREEN}Installing NGINX Ingress Controller ${INGRESS_VERSION}...${NC}"

# Apply the NGINX Ingress Controller manifest
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-${INGRESS_VERSION}/deploy/static/provider/cloud/deploy.yaml

echo ""
echo -e "${GREEN}Waiting for NGINX Ingress Controller to be ready...${NC}"
echo "This may take a minute or two..."

# Wait for the ingress controller to be ready
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=300s

echo ""
echo -e "${GREEN}✓ NGINX Ingress Controller installed successfully!${NC}"
echo ""

# Get the service details
echo "Ingress Controller Service:"
kubectl get svc -n ingress-nginx ingress-nginx-controller

echo ""
echo "To get the external IP (if using LoadBalancer):"
echo "  kubectl get svc -n ingress-nginx ingress-nginx-controller"
echo ""
echo "To check ingress controller pods:"
echo "  kubectl get pods -n ingress-nginx"
echo ""
echo "For more information, visit:"
echo "  https://kubernetes.github.io/ingress-nginx/"

