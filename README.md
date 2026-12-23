# DeployFlow lab

This lab uses three Ubuntu 24.04 virtual machines in VirtualBox.

| Host | Private IP | RAM | Role |
| --- | --- | --- | --- |
| ubuntu-control | 192.168.56.10 | 2 GB | Run Ansible |
| ubuntu-cicd | 192.168.56.20 | 4 GB | Build and test |
| ubuntu-production | 192.168.56.30 | 2 GB | Serve the app |

Each VM has two virtual CPUs and a 25 GB virtual disk. The first adapter uses NAT for downloads. The second adapter connects the VMs to the Windows host on a private network.

This is the initial lab setup. The pipeline is not deployed yet.
