# Quick Start Guide

This is a condensed version of the setup process. For detailed instructions, see [README.md](README.md).

## Prerequisites

- Terraform (>= 1.0)
- kubectl
- Hetzner Cloud account with API token
- SSH key added to Hetzner Cloud

## Setup Steps

### 1. Configure Terraform

```bash
cp examples/terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your Hetzner Cloud API token and SSH key ID
```

### 2. Deploy Cluster

```bash
terraform init
terraform plan
terraform apply
```

### 3. Configure kubectl

```bash
./scripts/setup-kubeconfig.sh
```

### 4. Install Components

```bash
# Install Hetzner Cloud Controller Manager (for LoadBalancer support)
# Option 1: Use .env file (recommended)
cp .env.example .env
# Edit .env and set HCLOUD_TOKEN
./scripts/install-hetzner-ccm.sh

# Option 2: Export directly
export HCLOUD_TOKEN=your_token_here
./scripts/install-hetzner-ccm.sh

# Install NGINX Ingress Controller
./scripts/install-nginx-ingress.sh

# Configure LoadBalancer
./scripts/setup-ingress-lb.sh
```

### 5. Configure DNS

Get the LoadBalancer IP:
```bash
kubectl get svc -n ingress-nginx ingress-nginx-controller
```

Add DNS A record pointing to the LoadBalancer IP.

### 6. Deploy Test Application

```bash
# Edit examples/test-app.yaml and change the domain
kubectl apply -f examples/test-app.yaml
```

### 7. Test

```bash
# Wait for DNS propagation, then:
curl http://test.yourdomain.com

# Or test immediately with Host header:
curl -H "Host: test.yourdomain.com" http://<LoadBalancer-IP>
```

## Optional: TLS/HTTPS

```bash
# Install cert-manager
./scripts/install-cert-manager.sh

# Create ClusterIssuer (edit email first!)
kubectl apply -f examples/cluster-issuer-example.yaml

# Update your ingress to use TLS (see examples/ingress-example.yaml)
```

## Managing Your Cluster

### Power Off/On Servers

To save costs when not using the cluster:

```bash
# Power off all servers (saves compute costs, keeps storage)
./scripts/power-off.sh

# Power on all servers
./scripts/power-on.sh
```

**Note:** Requires `hcloud` CLI: `brew install hcloud` (macOS) or download from [Hetzner CLI releases](https://github.com/hetznercloud/cli/releases)

## Troubleshooting

- **Can't connect to cluster**: Run `./scripts/setup-kubeconfig.sh` again
- **LoadBalancer pending**: Check Hetzner CCM is running: `kubectl get pods -n kube-system | grep hcloud`
- **Ingress not working**: Check DNS and ingress logs: `kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller`

For more details, see [README.md](README.md).

