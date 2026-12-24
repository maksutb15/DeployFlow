terraform {
  required_version = ">= 1.6.0"
  backend "local" {
    path = "test.tfstate"
  }
}

resource "terraform_data" "sandbox_vm" {
  input = {
    name = "df-tofu-sandbox"
    uuid = "3c94c42d-9fd5-4bdb-a4c1-8d3d301584cf"
  }

  provisioner "local-exec" {
    interpreter = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned", "-File"]
    command     = "./create-test.ps1"
    environment = {
      TEST_NAME = self.input.name
      TEST_UUID = self.input.uuid
    }
  }
}

output "test_vm" {
  value = terraform_data.sandbox_vm.output
}
