output "network_id" {
  description = "Private network ID for Hetzner Cloud Controller Manager"
  value       = module.k3s_cluster.network_id
}

output "master_node_ip" {
  description = "Public IP address of the master node"
  value       = module.k3s_cluster.master_node_ip
}

output "master_node_private_ip" {
  description = "Private IP address of the master node"
  value       = module.k3s_cluster.master_node_private_ip
}

output "worker_node_ips" {
  description = "Public IP addresses of worker nodes"
  value       = module.k3s_cluster.worker_node_ips
}

output "cluster_name" {
  description = "Name of the cluster"
  value       = module.k3s_cluster.cluster_name
}

