#!/bin/bash

# Script to power on all cluster servers

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
CLUSTER_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$CLUSTER_DIR"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}Powering on cluster servers...${NC}"
echo ""

# Check if hcloud CLI is available
if ! command -v hcloud &> /dev/null; then
    echo -e "${RED}Error: hcloud CLI is not installed${NC}"
    echo ""
    echo "Install it with:"
    echo "  # macOS"
    echo "  brew install hcloud"
    echo ""
    echo "  # Linux"
    echo "  # Download from: https://github.com/hetznercloud/cli/releases"
    exit 1
fi

# Check if Terraform has been applied
if [ ! -f terraform.tfstate ] && [ ! -f terraform.tfstate.backup ]; then
    echo -e "${RED}Error: Terraform state not found${NC}"
    echo "Make sure you've run 'terraform apply' first"
    exit 1
fi

# Get cluster name from Terraform
CLUSTER_NAME=$(terraform output -raw cluster_name 2>/dev/null || echo "")
if [ -z "$CLUSTER_NAME" ]; then
    echo -e "${YELLOW}Warning: Could not get cluster name from Terraform${NC}"
    echo "Trying to find servers manually..."
    CLUSTER_NAME=""
fi

# Get server names from Terraform outputs
MASTER_IP=$(terraform output -raw master_node_ip 2>/dev/null || echo "")
WORKER_IPS=$(terraform output -json worker_node_ips 2>/dev/null || echo "[]")

if [ -z "$MASTER_IP" ]; then
    echo -e "${RED}Error: Could not get server information from Terraform${NC}"
    echo "Make sure Terraform has been applied and outputs are available"
    exit 1
fi

echo "Finding servers..."

# Find master server by IP
MASTER_SERVER=$(hcloud server list -o columns=name,ipv4 | grep "$MASTER_IP" | awk '{print $1}' || echo "")

if [ -z "$MASTER_SERVER" ]; then
    echo -e "${YELLOW}Warning: Could not find master server by IP${NC}"
    echo "Trying to find by cluster name pattern..."
    if [ ! -z "$CLUSTER_NAME" ]; then
        MASTER_SERVER=$(hcloud server list -o columns=name | grep -i "$CLUSTER_NAME.*master" | head -1 || echo "")
    fi
fi

# Find worker servers
WORKER_SERVERS=()
if [ ! -z "$CLUSTER_NAME" ]; then
    WORKER_SERVERS=($(hcloud server list -o columns=name | grep -i "$CLUSTER_NAME.*worker" || true))
else
    # Try to find workers by IP
    for IP in $(echo "$WORKER_IPS" | jq -r '.[]' 2>/dev/null || echo ""); do
        WORKER=$(hcloud server list -o columns=name,ipv4 | grep "$IP" | awk '{print $1}' || echo "")
        if [ ! -z "$WORKER" ]; then
            WORKER_SERVERS+=("$WORKER")
        fi
    done
fi

# Collect all servers
ALL_SERVERS=()
if [ ! -z "$MASTER_SERVER" ]; then
    ALL_SERVERS+=("$MASTER_SERVER")
fi
for WORKER in "${WORKER_SERVERS[@]}"; do
    if [ ! -z "$WORKER" ]; then
        ALL_SERVERS+=("$WORKER")
    fi
done

if [ ${#ALL_SERVERS[@]} -eq 0 ]; then
    echo -e "${RED}Error: No servers found${NC}"
    echo ""
    echo "Available servers:"
    hcloud server list
    exit 1
fi

echo "Found servers:"
for SERVER in "${ALL_SERVERS[@]}"; do
    STATUS=$(hcloud server describe "$SERVER" -o format='{{.Status}}' 2>/dev/null || echo "unknown")
    echo "  - $SERVER (Status: $STATUS)"
done
echo ""

# Confirm action
read -p "Power on these servers? (y/N): " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

# Power on each server
echo ""
for SERVER in "${ALL_SERVERS[@]}"; do
    STATUS=$(hcloud server describe "$SERVER" -o format='{{.Status}}' 2>/dev/null || echo "unknown")
    
    if [ "$STATUS" = "off" ]; then
        echo -e "${GREEN}Powering on $SERVER...${NC}"
        hcloud server poweron "$SERVER" || echo -e "${YELLOW}Warning: Failed to power on $SERVER${NC}"
    elif [ "$STATUS" = "running" ]; then
        echo -e "${YELLOW}$SERVER is already running${NC}"
    else
        echo -e "${YELLOW}$SERVER is $STATUS (may need to wait)${NC}"
    fi
done

echo ""
echo -e "${GREEN}✓ Power on complete!${NC}"
echo ""
echo "Servers are powering on. This may take a minute."
echo ""
echo "To check server status:"
echo "  hcloud server list"
echo ""
echo "To verify cluster is ready:"
echo "  kubectl get nodes"
echo ""
echo "Note: It may take a few minutes for K3s to fully start on all nodes."

