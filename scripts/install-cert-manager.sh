#!/bin/bash

# Script to install cert-manager for Let's Encrypt certificates

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}Installing cert-manager...${NC}"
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

echo "Current context: $(kubectl config current-context)"
echo ""

# cert-manager version
CERT_MANAGER_VERSION="v1.16.2"

echo -e "${GREEN}Installing cert-manager ${CERT_MANAGER_VERSION}...${NC}"

# Install cert-manager CRDs
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/${CERT_MANAGER_VERSION}/cert-manager.yaml

echo ""
echo -e "${GREEN}Waiting for cert-manager to be ready...${NC}"
echo "This may take a minute or two..."

# Wait for cert-manager to be ready
kubectl wait --namespace cert-manager \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/instance=cert-manager \
  --timeout=300s

echo ""
echo -e "${GREEN}✓ cert-manager installed successfully!${NC}"
echo ""
echo -e "${YELLOW}Next step: Create a ClusterIssuer for Let's Encrypt${NC}"
echo "See: examples/cluster-issuer-example.yaml"
echo ""
echo "Or create one manually:"
echo "  kubectl apply -f examples/cluster-issuer-example.yaml"
echo "  # Don't forget to update the email address!"

