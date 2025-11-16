terraform {
  required_version = ">= 1.0"
  
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.52"
    }
  }
}

module "k3s_cluster" {
  source = "./terraform-module"

  hcloud_token = var.hcloud_token
  ssh_key_ids  = var.ssh_key_ids
  environment  = var.environment
  cluster_name = var.cluster_name
  worker_count = var.worker_count
  server_type  = var.server_type
  location     = var.location
}

