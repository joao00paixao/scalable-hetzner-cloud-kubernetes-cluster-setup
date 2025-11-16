output "network_id" {
  description = "Private network ID for Hetzner Cloud Controller Manager"
  value       = hcloud_network.private_network.id
}

output "master_node_ip" {
  description = "Public IP address of the master node"
  value       = hcloud_server.master_node.ipv4_address
}

output "master_node_private_ip" {
  description = "Private IP address of the master node"
  value       = try(
    [for network in hcloud_server.master_node.network : network.ip if tostring(network.network_id) == tostring(hcloud_network.private_network.id)][0],
    [for network in hcloud_server.master_node.network : network.ip][0]
  )
}

output "worker_node_ips" {
  description = "Public IP addresses of worker nodes"
  value       = [for node in hcloud_server.worker_nodes : node.ipv4_address]
}

output "worker_node_private_ips" {
  description = "Private IP addresses of worker nodes"
  value       = [
    for node in hcloud_server.worker_nodes : try(
      [for network in node.network : network.ip if tostring(network.network_id) == tostring(hcloud_network.private_network.id)][0],
      [for network in node.network : network.ip][0]
    )
  ]
}

output "cluster_name" {
  description = "Name of the cluster"
  value       = "${var.cluster_name}-${var.environment}"
}

output "kubeconfig_instructions" {
  description = "Instructions to access the cluster"
  value       = "Run: ssh root@${hcloud_server.master_node.ipv4_address} 'sudo cat /etc/rancher/k3s/k3s.yaml' > kubeconfig.yaml && sed -i '' 's/127.0.0.1/${hcloud_server.master_node.ipv4_address}/g' kubeconfig.yaml"
}

