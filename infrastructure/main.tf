terraform {
  required_version = ">= 1.6.0"
}

locals {
  project_name = "DeployFlow"
  environment  = "local"
  network      = "192.168.56.0/24"
}