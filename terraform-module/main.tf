# Configure the Hetzner Cloud Provider
terraform {
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.52"
    }
  }
}

provider "hcloud" {
  token = var.hcloud_token
}

# Create a private network for the cluster
resource "hcloud_network" "private_network" {
  name     = "${var.cluster_name}-${var.environment}"
  ip_range = var.network_cidr
}

resource "hcloud_network_subnet" "private_network_subnet" {
  type         = "cloud"
  network_id   = hcloud_network.private_network.id
  network_zone = var.network_zone
  ip_range     = var.subnet_cidr
}

# Read and template cloud-init scripts
locals {
  master_user_data = templatefile("${path.module}/cloud-init-master.yaml", {
    master_ip = var.master_ip
  })
  worker_user_data = templatefile("${path.module}/cloud-init-worker.yaml", {
    master_ip = var.master_ip
  })
}

# Create the master node
resource "hcloud_server" "master_node" {
  name        = "${var.cluster_name}-${var.environment}-master"
  image       = "ubuntu-24.04"
  server_type = var.server_type
  location    = var.location
  ssh_keys    = var.ssh_key_ids
  user_data   = local.master_user_data

  network {
    network_id = hcloud_network.private_network.id
    ip         = var.master_ip
  }

  labels = {
    role        = "master"
    environment = var.environment
    cluster     = var.cluster_name
  }
}

# Create worker nodes
resource "hcloud_server" "worker_nodes" {
  count       = var.worker_count
  name        = "${var.cluster_name}-${var.environment}-worker-${count.index}"
  image       = "ubuntu-24.04"
  server_type = var.server_type
  location    = var.location
  ssh_keys    = var.ssh_key_ids
  user_data   = local.worker_user_data

  network {
    network_id = hcloud_network.private_network.id
    ip         = cidrhost(var.subnet_cidr, 20 + count.index)
  }

  labels = {
    role        = "worker"
    environment = var.environment
    cluster     = var.cluster_name
  }

  depends_on = [hcloud_server.master_node]
}

