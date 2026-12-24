# DeployFlow

A small team needs to build a website and check which release is live. DeployFlow runs the build on a separate Ubuntu server while the current site stays online. The Python app serves a version page and a JSON health endpoint.

**Current release** — 1.0, built from Gitea commit `fcf6033`. Jenkins builds the image after a manual start. I copy it to production over SSH. A separate PowerShell command checks the running lab.

## Try the app locally

From the repository root, run the following command with Python 3.12. The app uses the Python standard library.

    python app/server.py

Open [the page](http://127.0.0.1:8765/) and click **Check again**. The [health endpoint](http://127.0.0.1:8765/health) should return HTTP 200 and `{"status": "ok", "version": "1.0"}`.

To try Docker instead, stop the Python process first.

    docker build -t deployflow:local app
    docker run --rm --user 10001:10001 -p 127.0.0.1:8765:8765 deployflow:local

## Lab architecture

| Ubuntu Server 24.04 VM | Host-only IP | Role |
| --- | --- | --- |
| ubuntu-control | 192.168.56.10 | Ansible checks the hosts over SSH |
| ubuntu-cicd | 192.168.56.20 | Gitea on 3000, Jenkins on 8080 and a build agent |
| ubuntu-production | 192.168.56.30 | Nginx on 80 and the Python app in Docker |

The Windows laptop uses 192.168.56.1. Each main VM has a NAT adapter for downloads and a host-only adapter for lab traffic. A fourth VM, df-tofu-sandbox, has no network connection.

    Gitea main → Jenkins agent → Docker image → manual SCP transfer → production
    Browser → Nginx on 192.168.56.30:80 → app on 127.0.0.1:8765

## Build and deployment

The [app directory](app) contains the three files from the local Gitea repository. GitHub holds the full lab layout, so its commit IDs differ from the Gitea IDs.

- [Agent-Build-Check](ci/build.sh) is the shell step of a Jenkins freestyle job on df-docker-agent. It checks the pinned Gitea revision and builds the image. If you create a new Gitea repository, review and update the expected commit and image tag.
- [Deploy_Flow-Pipeline](ci/Jenkinsfile) checks tools, Git access and HTTP connectivity. It runs separately from the build.
- [Lab setup](SETUP.md) covers VM preparation, service configuration, firewall rules and the manual image transfer.

## Check the existing lab

Start the three main VMs. The Windows scripts use OpenSSH, curl, VirtualBox and the local lab key and verified host keys in `%LOCALAPPDATA%\LinuxExamLab`. The Jenkins check uses the lab credential stored on the CI server. Keep these files private.

Run from the repository root in Windows PowerShell.

    powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\smoke.ps1

The script checks the running VMs, SSH, UFW, Ansible, Gitea, Jenkins build history, Docker, Nginx, the site and the expected version. It exits with code 1 if any check fails. It does not trigger a build or a deployment.

On ubuntu-control, put ansible.cfg, inventory.ini and verify.yml together and run the following commands from that directory.

    ansible -i inventory.ini all -m ping -o
    ansible-playbook -i inventory.ini verify.yml

## Recorded results and limits

- [Smoke tests](evidence/smoke.txt) — 12 passed, 0 failed.
- [Ansible](evidence/ansible.txt) — three hosts checked, zero changes and zero failures.
- [OpenTofu](evidence/sandbox.txt) — one isolated test VM created. The Windows home path is masked in the log.

OpenTofu describes the three main servers as outputs. A separate sandbox experiment creates one VM. The Ansible playbook verifies existing services. A full rebuild from scratch and deployment to production still require manual steps.
