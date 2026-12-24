variable "control" {
  type = object({
    name   = string
    ip     = string
    memory = number
    cpus   = number
  })

  default = {
    name   = "ubuntu-control"
    ip     = "192.168.56.10"
    memory = 2048
    cpus   = 2
  }
}
variable "cicd" {
  type = object({
    name   = string
    ip     = string
    memory = number
    cpus   = number
  })

  default = {
    name   = "ubuntu-cicd"
    ip     = "192.168.56.20"
    memory = 4096
    cpus   = 1
  }
}

variable "production" {
  type = object({
    name   = string
    ip     = string
    memory = number
    cpus   = number
  })

  default = {
    name   = "ubuntu-production"
    ip     = "192.168.56.30"
    memory = 2048
    cpus   = 1
  }
}
