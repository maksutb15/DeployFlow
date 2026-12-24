# Lab setup notes

These steps describe the Windows and Ubuntu lab. Use an isolated lab network. The HTTP endpoints and the passwordless sudo account are for local practice.

## Main virtual machines

1. Prepare VirtualBox, Python with pycdlib and a host-only adapter named VirtualBox Host-Only Ethernet Adapter. Set the host address to 192.168.56.1/24.
2. In a fresh working directory outside Git, prepare a 25 GB Ubuntu 24.04 cloud disk named base.vdi and your own SSH public key named labkey.pub. Keep the private key outside Git.
3. Run [setup.py](infrastructure/setup.py) from that working directory using its absolute path. It uses VBoxManage and cloud-init to clone the disk, set the addresses, add the ubuntu account and boot the VMs. It stops if an existing lab is detected. The server applications need separate setup.
4. Verify SSH host fingerprints at the VM consoles. Store the verified known_hosts and the private labkey under %LOCALAPPDATA%\LinuxExamLab for the Windows scripts. Use a separate control key for Ansible. Authorize it on both target VMs from 192.168.56.10. Install Ansible on control and Docker Engine on CI and production.

## CI server

The lab uses the following containers on a Docker network named lab-services. These commands are for a fresh CI host after firewall setup.

    sudo docker network create lab-services
    sudo docker run -d --name gitea --network lab-services --restart unless-stopped --user 1000:1000 -p 192.168.56.20:3000:3000 -v gitea_config:/etc/gitea -v gitea_data:/var/lib/gitea -e GITEA__service__DISABLE_REGISTRATION=true gitea/gitea:latest-rootless
    sudo docker run -d --name jenkins --network lab-services --restart unless-stopped -p 192.168.56.20:8080:8080 -v jenkins_home:/var/jenkins_home jenkins/jenkins:lts-jdk21

Complete initial setup on each service. Create developer/deployflow in Gitea with the app files at the root of main. Configure the two Jenkins jobs listed in the README. The smoke script expects a local Jenkins account named labadmin and its credential in ~/.config/deployflow-lab/jenkins-admin on the CI host. Restrict file access to the account owner.

The [systemd units](ci) use a separate dfbuilder account, Java, Git, a Jenkins inbound WebSocket agent and rootless Docker with fuse-overlayfs. Prepare the rootless Docker prerequisites, /home/dfbuilder/agent and /opt/df-agent. Supply the rootless Docker launcher, agent.jar and the local agent secret at the paths in the units. The agent name is df-docker-agent. Enable df-docker and df-agent after setup. The smoke script expects df-web-guard to be active too.

## Access rules

Enable UFW on each server with default deny incoming. Allow the required SSH sources before enabling it. Keep a console open and verify a second SSH connection.

| Destination | TCP ports | Allowed hosts |
| --- | --- | --- |
| Control | 22 | Laptop |
| CI | 22, 3000, 8080 | Laptop and control |
| Production | 22 | Laptop and control |
| Production | 80 | Laptop, control and CI |

The CI host uses [an nftables rule](ci/df-web-guard.nft) before Docker port forwarding. Check interface names, install it at /etc/df-web-guard.nft and enable the matching systemd unit before exposing the CI services.

## Manual production release

On CI, export the image built by the rootless engine.

    sudo -Hu dfbuilder env DOCKER_HOST=unix:///run/dfdocker/docker.sock docker save deployflow-practice:fcf6033 > ~/deployflow.tar

From Windows PowerShell, copy the archive using the verified lab host keys.

    $lab = "$env:LOCALAPPDATA\LinuxExamLab"
    scp.exe -3 -i "$lab\labkey" -o "UserKnownHostsFile=$lab\known_hosts" -o StrictHostKeyChecking=yes ubuntu@192.168.56.20:/home/ubuntu/deployflow.tar ubuntu@192.168.56.30:/home/ubuntu/deployflow.tar

On a fresh production server with Docker and Nginx installed, load and start the image.

    sudo docker load -i ~/deployflow.tar
    sudo docker run -d --name deployflow --user 10001:10001 --restart unless-stopped -p 127.0.0.1:8765:8765 deployflow-practice:fcf6033
    curl -i http://127.0.0.1:8765/health

Back up the default Nginx site. Install [nginx.conf](nginx.conf) as /etc/nginx/sites-available/default with the default site enabled. This file is a server block. Test before reloading.

    sudo nginx -t && sudo systemctl reload nginx
    curl -i http://192.168.56.30/health

## Sandbox only

Run tofu init -backend=false and tofu validate separately in infrastructure and infrastructure/sandbox to check syntax. The sandbox uses terraform_data and a PowerShell local-exec provisioner. The recorded run used %LOCALAPPDATA%\LinuxExamLab\tofu-vbox-test and a specific base disk UUID. The script rejects other paths, disks and existing targets. Review those checks before adapting the sandbox to another lab. OpenTofu does not manage VM deletion here. The offline probe only checks the guest.
