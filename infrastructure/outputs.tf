output "project_name" {
  value = local.project_name
}

output "network" {
  value = local.network
}

output "control_server" {
  value = var.control
}
output "cicd_server" {
  value = var.cicd
}

output "production_server" {
  value = var.production
}