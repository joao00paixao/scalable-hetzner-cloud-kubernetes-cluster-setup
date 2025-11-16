#!/bin/bash

# Helper script to fetch kubeconfig from cluster and set up context switching

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
CLUSTER_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$CLUSTER_DIR"

KUBECONFIG_FILE="$CLUSTER_DIR/kubeconfig.yaml"
CONTEXT_NAME="hetzner-cluster"

# Step 1: Get master node IP from Terraform
echo -e "${GREEN}Fetching master node IP from Terraform...${NC}"
if ! command -v terraform &> /dev/null; then
    echo -e "${RED}Error: terraform command not found${NC}"
    exit 1
fi

MASTER_IP=$(terraform output -raw master_node_ip 2>/dev/null || echo "")

if [ -z "$MASTER_IP" ]; then
    echo -e "${RED}Error: Could not get master node IP from Terraform${NC}"
    echo -e "${YELLOW}Make sure Terraform has been applied and the cluster is running${NC}"
    exit 1
fi

echo -e "${GREEN}Master node IP: $MASTER_IP${NC}"
echo ""

# Step 2: Remove old SSH host key (in case cluster was recreated)
echo -e "${GREEN}Removing old SSH host key for $MASTER_IP...${NC}"
ssh-keygen -R "$MASTER_IP" 2>/dev/null || true
echo ""

# Step 3: Find SSH key to use
echo -e "${GREEN}Finding SSH key...${NC}"
SSH_KEY=""

# Try to find common SSH key locations
if [ -f ~/.ssh/id_ed25519 ]; then
    SSH_KEY=~/.ssh/id_ed25519
elif [ -f ~/.ssh/id_rsa ]; then
    SSH_KEY=~/.ssh/id_rsa
elif [ -f ~/.ssh/id_ecdsa ]; then
    SSH_KEY=~/.ssh/id_ecdsa
fi

# Build SSH command with key if found
SSH_CMD="ssh -o StrictHostKeyChecking=accept-new"
if [ -n "$SSH_KEY" ]; then
    SSH_CMD="$SSH_CMD -i $SSH_KEY"
    echo -e "${GREEN}Using SSH key: $SSH_KEY${NC}"
else
    echo -e "${YELLOW}No SSH key found in default locations. Trying without explicit key...${NC}"
    echo -e "${YELLOW}If this fails, add your key: ssh-add ~/.ssh/your_key${NC}"
fi
echo ""

# Step 4: Download kubeconfig
echo -e "${GREEN}Downloading kubeconfig from master node...${NC}"
echo -e "${YELLOW}This will prompt for SSH authentication if needed${NC}"
echo ""

# Try to download kubeconfig (show errors for debugging)
SSH_OUTPUT=$($SSH_CMD root@"$MASTER_IP" 'sudo cat /etc/rancher/k3s/k3s.yaml' 2>&1)
SSH_EXIT_CODE=$?

if [ $SSH_EXIT_CODE -eq 0 ]; then
    echo "$SSH_OUTPUT" > "$KUBECONFIG_FILE"
    echo -e "${GREEN}✓ Kubeconfig downloaded${NC}"
else
    echo -e "${RED}Error: Failed to download kubeconfig${NC}"
    echo -e "${YELLOW}SSH Error details:${NC}"
    echo "$SSH_OUTPUT"
    echo ""
    echo -e "${YELLOW}Troubleshooting:${NC}"
    echo "  1. Add your SSH key to the agent: ssh-add ~/.ssh/id_ed25519 (or your key)"
    echo "  2. Make sure your SSH key is added to the Hetzner Cloud server"
    echo "  3. Check that the SSH key ID in terraform.tfvars matches your Hetzner Cloud SSH key"
    echo "  4. Try SSH manually: ssh -i ~/.ssh/your_key root@$MASTER_IP"
    echo "  5. Verify the server is running: terraform output master_node_ip"
    exit 1
fi

# Step 5: Update server address in kubeconfig
echo -e "${GREEN}Updating server address in kubeconfig...${NC}"
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS
    sed -i '' "s/127.0.0.1/$MASTER_IP/g" "$KUBECONFIG_FILE"
else
    # Linux
    sed -i "s/127.0.0.1/$MASTER_IP/g" "$KUBECONFIG_FILE"
fi
echo -e "${GREEN}✓ Server address updated${NC}"
echo ""

if [ ! -f "$KUBECONFIG_FILE" ]; then
    echo -e "${RED}Error: kubeconfig.yaml not found in $CLUSTER_DIR${NC}"
    exit 1
fi

# Step 6: Rename context in the kubeconfig file
echo -e "${GREEN}Setting up Kubernetes context: $CONTEXT_NAME${NC}"
echo ""
echo -e "${GREEN}Renaming context to '$CONTEXT_NAME'...${NC}"
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS
    sed -i.bak "s/name: default/name: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i.bak "s/cluster: default/cluster: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i.bak "s/user: default/user: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i.bak "s/current-context: default/current-context: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    rm -f "$KUBECONFIG_FILE.bak"
else
    # Linux
    sed -i "s/name: default/name: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i "s/cluster: default/cluster: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i "s/user: default/user: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
    sed -i "s/current-context: default/current-context: $CONTEXT_NAME/g" "$KUBECONFIG_FILE"
fi

# Step 7: Merge with existing kubeconfig
echo -e "${GREEN}Merging with existing ~/.kube/config...${NC}"
if [ ! -f ~/.kube/config ]; then
    mkdir -p ~/.kube
    cp "$KUBECONFIG_FILE" ~/.kube/config
    echo -e "${GREEN}✓ Created new ~/.kube/config${NC}"
else
    export KUBECONFIG=~/.kube/config:"$KUBECONFIG_FILE"
    kubectl config view --flatten > ~/.kube/config.tmp
    mv ~/.kube/config.tmp ~/.kube/config
    echo -e "${GREEN}✓ Merged with existing config${NC}"
fi

# Step 8: Set the new context as current
echo -e "${GREEN}Setting current context to '$CONTEXT_NAME'...${NC}"
kubectl config use-context "$CONTEXT_NAME"

echo ""
echo -e "${GREEN}✓ Setup complete!${NC}"
echo ""
echo -e "${GREEN}Available contexts:${NC}"
kubectl config get-contexts
echo ""
echo -e "${GREEN}Current context: $(kubectl config current-context)${NC}"
echo ""
echo -e "${YELLOW}To switch contexts:${NC}"
echo "  kubectl config use-context $CONTEXT_NAME"

