# Hetzner Scalable Kubernetes Cluster Setup Guide

A complete guide to setting up a scalable Kubernetes cluster on Hetzner Cloud using Terraform and K3s. This guide includes everything you need to deploy a production-ready cluster with ingress, load balancing, and optional GitOps support.

## Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Complete Setup Guide](#complete-setup-guide)
- [Architecture](#architecture)
- [Cost Estimation](#cost-estimation)
- [Troubleshooting](#troubleshooting)
- [Additional Resources](#additional-resources)

## Overview

This guide provides a complete setup for a Kubernetes cluster on Hetzner Cloud using:

- **K3s**: Lightweight Kubernetes distribution
- **Terraform**: Infrastructure as Code
- **Hetzner Cloud Controller Manager**: For LoadBalancer support
- **NGINX Ingress Controller**: For routing traffic
- **Optional: Argo CD**: For GitOps workflows

### Features

- ✅ Automated cluster provisioning with Terraform
- ✅ Private networking between nodes
- ✅ Automatic LoadBalancer creation
- ✅ Ingress support with NGINX
- ✅ Scalable architecture (add/remove workers easily)
- ✅ Cost-effective (pay only for what you use)
- ✅ Optional TLS/HTTPS with Let's Encrypt
- ✅ Optional GitOps with Argo CD

## Prerequisites

Before you begin, ensure you have:

1. **Terraform** (>= 1.0) installed
   ```bash
   # macOS
   brew install terraform
   
   # Linux
   # Download from https://www.terraform.io/downloads
   ```

2. **kubectl** installed
   ```bash
   # macOS
   brew install kubectl
   
   # Linux
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
   sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
   ```

3. **Hetzner Cloud Account** with:
   - API token (read and write permissions)
   - SSH key added to Hetzner Cloud

4. **SSH Key** (for accessing nodes)
   ```bash
   # Generate if you don't have one
   ssh-keygen -t ed25519 -C "your_email@example.com"
   ```

## Quick Start

```bash
# 1. Clone or copy this guide
cd hetzner-cluster-setup-guide

# 2. Set up your environment
cp examples/terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your Hetzner Cloud API token and SSH key ID

# 3. Initialize and deploy
terraform init
terraform plan
terraform apply

# 4. Configure kubectl
./scripts/setup-kubeconfig.sh

# 5. Install Hetzner Cloud Controller Manager
./scripts/install-hetzner-ccm.sh

# 6. Install NGINX Ingress
./scripts/install-nginx-ingress.sh
./scripts/setup-ingress-lb.sh
```

## Complete Setup Guide

### Step 1: Get Your Hetzner Cloud Credentials

1. **Create API Token**
   - Go to [Hetzner Cloud Console](https://console.hetzner.cloud/)
   - Navigate to **Security** → **API Tokens**
   - Create a new token with read and write permissions
   - Copy the token (you'll only see it once)

2. **Add SSH Key**
   - Go to **Security** → **SSH Keys**
   - Click **Add SSH Key**
   - Paste your public SSH key: `cat ~/.ssh/id_ed25519.pub`
   - Note the SSH Key ID (shown in the console)

3. **Find SSH Key ID** (if needed)
   ```bash
   # If you have HCLOUD_TOKEN set
   export HCLOUD_TOKEN=your_token_here
   curl -H "Authorization: Bearer $HCLOUD_TOKEN" \
     https://api.hetzner.cloud/v1/ssh_keys | jq '.ssh_keys[] | {id, name}'
   ```

### Step 2: Configure Terraform

1. **Copy example configuration**
   ```bash
   cp examples/terraform.tfvars.example terraform.tfvars
   ```

2. **Edit `terraform.tfvars`**
   ```hcl
   hcloud_token = "your_hetzner_api_token_here"
   ssh_key_ids  = [123456]  # Replace with your SSH key ID
   cluster_name = "my-cluster"
   worker_count = 2
   server_type  = "cx23"    # See Hetzner pricing for options
   location     = "fsn1"    # fsn1, nbg1, hel1, etc.
   ```

   **Alternative: Use `.env` file for scripts**
   
   Some scripts (like `install-hetzner-ccm.sh`) can read from a `.env` file:
   ```bash
   cp .env.example .env
   # Edit .env and set HCLOUD_TOKEN
   ```
   
   This is useful if you prefer environment variables over terraform.tfvars for sensitive values.

3. **Review `main.tf`** (if needed)
   - The main configuration uses the Terraform module
   - Defaults are usually fine, but you can customize

### Step 3: Deploy the Cluster

```bash
# Initialize Terraform
terraform init

# Review what will be created
terraform plan

# Deploy (takes 3-5 minutes)
terraform apply
```

This creates:
- Private network for cluster communication
- Master node (control plane)
- Worker nodes (configurable count)
- All nodes connected via private network

### Step 4: Configure kubectl

```bash
# This script will:
# - Download kubeconfig from master node
# - Update server address
# - Merge with your existing kubeconfig
# - Set up context switching
./scripts/setup-kubeconfig.sh
```

**Verify access:**
```bash
kubectl get nodes
kubectl config current-context
```

### Step 5: Install Hetzner Cloud Controller Manager

This enables LoadBalancer support for services:

```bash
# Make sure HCLOUD_TOKEN is in your environment or .env file
export HCLOUD_TOKEN=your_token_here
./scripts/install-hetzner-ccm.sh
```

The script will:
- Install Hetzner Cloud Controller Manager
- Configure it with your API token and network ID
- Enable automatic LoadBalancer creation

### Step 6: Install NGINX Ingress Controller

```bash
./scripts/install-nginx-ingress.sh
```

This installs the NGINX Ingress Controller and waits for it to be ready.

### Step 7: Configure Ingress with LoadBalancer

```bash
./scripts/setup-ingress-lb.sh
```

This will:
- Configure NGINX Ingress to use LoadBalancer type
- Create a Hetzner Cloud Load Balancer automatically
- Display the LoadBalancer IP address

**Important:** Note the LoadBalancer IP address - you'll need it for DNS configuration.

### Step 8: Configure DNS

Point your domain to the LoadBalancer IP:

1. **Get the LoadBalancer IP:**
   ```bash
   kubectl get svc -n ingress-nginx ingress-nginx-controller
   # Look for EXTERNAL-IP
   ```

2. **Add DNS Record(s):**

   **Option A: Wildcard DNS (Recommended)**
   
   This allows any subdomain to automatically resolve:
   
   - Go to your DNS provider
   - Add a wildcard A record:
     - **Type:** A Record
     - **Name:** `*` (wildcard - matches all subdomains)
     - **Value:** `<LoadBalancer-IP>`
     - **TTL:** 300
   
   **Option B: Specific Subdomain**
   
   - Add an A record:
     - **Type:** A Record
     - **Name:** `dev` (for `dev.yourdomain.com`)
     - **Value:** `<LoadBalancer-IP>`
     - **TTL:** 300

3. **Verify DNS:**
   ```bash
   dig yourdomain.com
   # Should return the LoadBalancer IP
   ```

### Step 9: Deploy Test Application

Create a simple test application to verify everything works:

```bash
# Create namespace
kubectl create namespace test

# Deploy nginx
kubectl create deployment nginx --image=nginx -n test

# Expose as service
kubectl expose deployment nginx --port=80 -n test

# Create ingress
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: nginx-ingress
  namespace: test
spec:
  ingressClassName: nginx
  rules:
  - host: test.yourdomain.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: nginx
            port:
              number: 80
EOF
```

**Test the setup:**
```bash
# Wait for DNS propagation (can take a few minutes)
curl http://test.yourdomain.com

# Or test immediately with Host header
curl -H "Host: test.yourdomain.com" http://<LoadBalancer-IP>
```

### Step 10: Set Up TLS/HTTPS (Optional)

To enable HTTPS with automatic Let's Encrypt certificates:

1. **Install cert-manager:**
   ```bash
   ./scripts/install-cert-manager.sh
   ```

2. **Create ClusterIssuer:**
   ```bash
   cat <<EOF | kubectl apply -f -
   apiVersion: cert-manager.io/v1
   kind: ClusterIssuer
   metadata:
     name: letsencrypt-prod
   spec:
     acme:
       server: https://acme-v02.api.letsencrypt.org/directory
       email: your-email@example.com  # Change this!
       privateKeySecretRef:
         name: letsencrypt-prod
       solvers:
       - http01:
           ingress:
             class: nginx
   EOF
   ```

3. **Update your Ingress to use TLS:**
   ```yaml
   apiVersion: networking.k8s.io/v1
   kind: Ingress
   metadata:
     name: nginx-ingress
     namespace: test
     annotations:
       cert-manager.io/cluster-issuer: "letsencrypt-prod"
   spec:
     ingressClassName: nginx
     tls:
     - hosts:
       - test.yourdomain.com
       secretName: test-tls
     rules:
     - host: test.yourdomain.com
       http:
         paths:
         - path: /
           pathType: Prefix
           backend:
             service:
               name: nginx
               port:
                 number: 80
   ```

4. **Wait for certificate (2-5 minutes):**
   ```bash
   kubectl get certificate -n test
   kubectl describe certificate test-tls -n test
   ```

5. **Test HTTPS:**
   ```bash
   curl https://test.yourdomain.com
   ```

### Step 11: Set Up Argo CD (Optional - GitOps)

Argo CD enables GitOps workflows - your GitHub repository becomes the source of truth.

1. **Install Argo CD:**
   ```bash
   ./scripts/install-argocd.sh
   ```

2. **Get admin password:**
   ```bash
   ./scripts/get-argocd-admin-password.sh
   ```

3. **Access Argo CD UI:**
   ```bash
   # Port-forward
   kubectl port-forward svc/argocd-server -n argocd 8080:443
   # Open: https://localhost:8080
   # Username: admin
   # Password: (from step 2)
   ```

4. **Configure GitHub Repository (for private repos):**
   ```bash
   ./scripts/create-github-repo-secret.sh
   ```

5. **Create Argo CD Application:**
   ```yaml
   apiVersion: argoproj.io/v1alpha1
   kind: Application
   metadata:
     name: my-app
     namespace: argocd
   spec:
     project: default
     source:
       repoURL: https://github.com/yourusername/your-repo
       targetRevision: main
       path: k8s-manifests
     destination:
       server: https://kubernetes.default.svc
       namespace: default
     syncPolicy:
       automated:
         prune: true
         selfHeal: true
   ```

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Hetzner Cloud                        │
│                                                         │
│  ┌──────────────┐      ┌──────────────┐                │
│  │ Master Node  │      │ Worker Nodes │                │
│  │ (K3s)       │◄─────►│ (K3s Agent)  │                │
│  │ 10.0.1.10   │      │ 10.0.1.20+   │                │
│  └──────────────┘      └──────────────┘                │
│         │                    │                         │
│         └─────────┬──────────┘                         │
│                   │                                     │
│            Private Network                             │
│            (10.0.0.0/16)                               │
│                                                         │
│  ┌──────────────────────────────────────┐             │
│  │  Load Balancer (Hetzner CCM)         │             │
│  │  → NGINX Ingress Controller          │             │
│  │  → Your Applications                 │             │
│  └──────────────────────────────────────┘             │
└─────────────────────────────────────────────────────────┘
```

### Components

- **Master Node**: Runs K3s control plane, manages cluster
- **Worker Nodes**: Run your application workloads
- **Private Network**: Secure communication between nodes
- **Hetzner Cloud Controller Manager**: Manages LoadBalancers
- **NGINX Ingress**: Routes external traffic to services
- **Load Balancer**: Provides external IP for ingress

## Cost Estimation

Based on Hetzner Cloud pricing (as of 2025):

| Resource | Price/Month |
|----------|-------------|
| **Servers** | |
| cx11 (1 CPU, 2GB RAM, 20GB) | ~€3.29 |
| cx21 (2 CPU, 4GB RAM, 40GB) | ~€4.90 |
| cx23 (2 CPU, 4GB RAM, 40GB) | ~€4.90 |
| cax11 (2 CPU, 4GB RAM, 40GB) | ~€3.95 |
| cax21 (4 CPU, 8GB RAM, 80GB) | ~€7.90 |
| **Load Balancer** | ~€5.83 |

**Example costs:**

- **Small cluster** (1 master cx23 + 1 worker cx23 + LoadBalancer):
  - Running: ~€15.63/month
  - Powered off: ~€0.08/month (storage only)

- **Medium cluster** (1 master cx23 + 2 workers cx23 + LoadBalancer):
  - Running: ~€20.53/month

- **Large cluster** (1 master cax21 + 3 workers cax21 + LoadBalancer):
  - Running: ~€37.33/month

**Cost-saving tip:** You can power off servers when not in use using the provided scripts:
```bash
# Power off all cluster servers (saves compute costs, keeps storage)
./scripts/power-off.sh

# Power on all cluster servers
./scripts/power-on.sh
```

## Managing Your Cluster

### Power Off Servers (Save Costs)

Instead of destroying the cluster, you can power off servers to save costs while keeping them in Terraform state:

```bash
./scripts/power-off.sh
```

This script will:
- Find all cluster servers (master and workers)
- Show their current status
- Power them off to stop compute billing
- Keep storage (~€0.04/month per server)

**Note:** You'll need the `hcloud` CLI installed:
```bash
# macOS
brew install hcloud

# Linux
# Download from: https://github.com/hetznercloud/cli/releases
```

### Power On Servers

To power servers back on:

```bash
./scripts/power-on.sh
```

This will:
- Find all cluster servers
- Power them on
- Wait for them to start (may take a minute)

After powering on, verify the cluster is ready:
```bash
kubectl get nodes
```

### Destroy Resources

To permanently delete all resources:

```bash
terraform destroy
```

**Warning**: This will permanently delete all resources including:
- Servers
- Networks
- Load Balancers (created via Hetzner CCM)
- All data

Make sure you have backups if needed.

### Helper Scripts

The `scripts/` directory contains several helper scripts:

| Script | Purpose |
|--------|---------|
| `setup-kubeconfig.sh` | Download and configure kubectl access to the cluster |
| `install-hetzner-ccm.sh` | Install Hetzner Cloud Controller Manager (for LoadBalancer support) |
| `install-nginx-ingress.sh` | Install NGINX Ingress Controller |
| `setup-ingress-lb.sh` | Configure NGINX Ingress to use LoadBalancer type |
| `install-cert-manager.sh` | Install cert-manager for Let's Encrypt certificates |
| `power-off.sh` | Power off all cluster servers to save costs |
| `power-on.sh` | Power on all cluster servers |

All scripts are executable and include error checking and helpful output messages.

## Troubleshooting

### SSH Connection Issues

**Problem:** Can't connect to nodes

**Solutions:**
1. Verify SSH key ID in `terraform.tfvars` matches Hetzner Cloud
2. Check SSH key is added to agent: `ssh-add ~/.ssh/id_ed25519`
3. Try explicit key: `ssh -i ~/.ssh/your_key root@<master_ip>`
4. First deployment uses `root` user, later you can use `cluster` user

### Worker Nodes Not Joining

**Problem:** Worker nodes show as NotReady

**Solutions:**
1. Check worker logs:
   ```bash
   ssh root@<worker_ip> 'journalctl -u k3s-agent -n 50'
   ```
2. Verify master is running:
   ```bash
   ssh root@<master_ip> 'systemctl status k3s'
   ```
3. Check network connectivity between nodes
4. Verify token is accessible: `curl http://<master_ip>:8080/node-token`

### LoadBalancer Not Getting IP

**Problem:** LoadBalancer service shows `<pending>` for external IP

**Solutions:**
1. Verify Hetzner CCM is running:
   ```bash
   kubectl get pods -n kube-system | grep hcloud
   ```
2. Check CCM logs:
   ```bash
   kubectl logs -n kube-system -l app=hcloud-cloud-controller-manager
   ```
3. Verify API token is correct in secret:
   ```bash
   kubectl get secret hcloud -n kube-system -o yaml
   ```

### Ingress Not Working

**Problem:** Can't access application via domain

**Solutions:**
1. Check DNS resolution:
   ```bash
   dig yourdomain.com
   nslookup yourdomain.com
   ```
2. Verify ingress is configured:
   ```bash
   kubectl get ingress
   kubectl describe ingress <ingress-name>
   ```
3. Check ingress controller logs:
   ```bash
   kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller
   ```
4. Test with Host header (bypasses DNS):
   ```bash
   curl -H "Host: yourdomain.com" http://<LoadBalancer-IP>
   ```

### Terraform Errors

**Problem:** Various Terraform errors

**Common solutions:**
- **Provider not found**: Run `terraform init`
- **Authentication failed**: Verify `HCLOUD_TOKEN` is correct
- **Resource already exists**: Check Hetzner Console for existing resources
- **SSH key not unique**: SSH key already exists in Hetzner Cloud - use existing key ID

## Additional Resources

- [Hetzner Cloud Documentation](https://docs.hetzner.com/)
- [Hetzner Cloud Controller Manager](https://github.com/hetznercloud/hcloud-cloud-controller-manager)
- [K3s Documentation](https://k3s.io/)
- [NGINX Ingress Controller](https://kubernetes.github.io/ingress-nginx/)
- [Terraform Hetzner Provider](https://registry.terraform.io/providers/hetznercloud/hcloud/latest/docs)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Argo CD Documentation](https://argo-cd.readthedocs.io/)

## License

MIT

---

**Note:** This guide is provided as-is. Always review and test configurations before using in production.

