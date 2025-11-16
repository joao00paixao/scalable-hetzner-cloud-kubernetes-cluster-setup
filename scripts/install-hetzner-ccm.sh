#!/bin/bash

# Script to install Hetzner Cloud Controller Manager
# This enables LoadBalancer support for services

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR/.."

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}Installing Hetzner Cloud Controller Manager...${NC}"
echo ""

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}Error: kubectl is not installed or not in PATH${NC}"
    exit 1
fi

# Check if we can connect to the cluster
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}Error: Cannot connect to Kubernetes cluster${NC}"
    exit 1
fi

# Load environment variables from .env if it exists
if [ -f .env ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
      line=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
      if [[ "$line" =~ ^([^=]+)=(.*)$ ]]; then
        key="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"
        value="${value#\"}"
        value="${value%\"}"
        value="${value#\'}"
        value="${value%\'}"
        export "$key=$value"
      fi
    done < <(grep -v '^[[:space:]]*#' .env | grep -v '^[[:space:]]*$')
fi

# Check for HCLOUD_TOKEN in environment or prompt
if [ -z "$HCLOUD_TOKEN" ]; then
    echo -e "${YELLOW}HCLOUD_TOKEN not found in environment${NC}"
    read -sp "Enter your Hetzner Cloud API token: " HCLOUD_TOKEN
    echo ""
    if [ -z "$HCLOUD_TOKEN" ]; then
        echo -e "${RED}Error: HCLOUD_TOKEN is required${NC}"
        exit 1
    fi
fi

# Get network ID from Terraform
NETWORK_ID=$(terraform output -raw network_id 2>/dev/null || echo "")

if [ -z "$NETWORK_ID" ]; then
    echo -e "${YELLOW}Warning: Could not get network_id from Terraform output${NC}"
    echo "You may need to set it manually in the secret."
    read -p "Enter network ID (or press Enter to skip): " NETWORK_ID
fi

echo "Using Network ID: ${NETWORK_ID:-<will be set manually>}"
echo ""

# CCM Version
CCM_VERSION="v1.26.0"

echo -e "${GREEN}Installing Hetzner Cloud Controller Manager ${CCM_VERSION}...${NC}"

# Apply the CCM manifest
kubectl apply -f https://github.com/hetznercloud/hcloud-cloud-controller-manager/releases/download/${CCM_VERSION}/ccm-networks.yaml

# Create secret with Hetzner API token and network ID
echo -e "${GREEN}Creating Hetzner Cloud credentials secret...${NC}"

if [ ! -z "$NETWORK_ID" ]; then
    kubectl -n kube-system create secret generic hcloud \
        --from-literal=token="$HCLOUD_TOKEN" \
        --from-literal=network="$NETWORK_ID" \
        --dry-run=client -o yaml | kubectl apply -f -
else
    kubectl -n kube-system create secret generic hcloud \
        --from-literal=token="$HCLOUD_TOKEN" \
        --dry-run=client -o yaml | kubectl apply -f -
    echo -e "${YELLOW}Note: Network ID not set. You may need to update the secret manually:${NC}"
    echo "  kubectl -n kube-system edit secret hcloud"
fi

echo ""
echo -e "${GREEN}Waiting for Hetzner Cloud Controller Manager to be ready...${NC}"
kubectl wait --namespace kube-system \
  --for=condition=ready pod \
  --selector=app=hcloud-cloud-controller-manager \
  --timeout=300s

echo ""
echo -e "${GREEN}✓ Hetzner Cloud Controller Manager installed successfully!${NC}"
echo ""
echo "You can now use LoadBalancer type services."
echo "Check status: kubectl get pods -n kube-system | grep hcloud"

