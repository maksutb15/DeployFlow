# AI-assisted lab diagnostics for DeployFlow. Read-only checks of the running lab.
param([string]$ExpectedVersion = '1.0')
$ErrorActionPreference = 'Stop'
$lab = Join-Path $env:LOCALAPPDATA 'LinuxExamLab'
$script:passed = 0
$script:failed = 0

function Test-LabCondition([string]$Label, [scriptblock]$Check) {
    try {
        $detail = & $Check
        Write-Host ("[PASS] {0}  {1}" -f $Label, ($detail -join ' ')) -ForegroundColor Green
        $script:passed++
    } catch {
        Write-Host ("[FAIL] {0}  {1}" -f $Label, $_.Exception.Message) -ForegroundColor Red
        $script:failed++
    }
}

function Invoke-LabSsh([int]$Node, [string]$Command) {
    $opts = @('-o','BatchMode=yes','-o','ConnectTimeout=8','-o','StrictHostKeyChecking=yes',
        '-o','IdentitiesOnly=yes','-o',"UserKnownHostsFile=$lab\known_hosts",'-i',"$lab\labkey")
    $result = $Command | ssh.exe @opts "ubuntu@192.168.56.$Node" "tr -d '\r' | timeout 90 bash -eo pipefail"
    if ($LASTEXITCODE -ne 0) { throw "SSH or remote check failed on .$Node (exit $LASTEXITCODE)" }
    $result
}

function Read-LabPage([string]$Url) {
    $response = @(curl.exe --noproxy '*' --silent --show-error --max-time 12 --write-out '\n%{http_code}' $Url)
    if ($LASTEXITCODE -ne 0) { throw "Cannot reach $Url" }
    if ($response[-1] -ne '200') { throw "HTTP $($response[-1]) at $Url" }
    $response[0..($response.Length-2)] -join "`n"
}

Write-Host "DeployFlow | Live smoke tests | $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host 'Checks existing services and build history. No new build, provisioning or deployment.'
Test-LabCondition 'VirtualBox' {
    $running = & "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe" list runningvms
    if ($LASTEXITCODE) { throw 'VBoxManage failed' }
    foreach ($name in 'ubuntu-control','ubuntu-cicd','ubuntu-production') {
        if (!($running -match ('^"' + $name + '" '))) { throw "$name is not running" }
    }
    '3 VMs running'
}

foreach ($node in 10,20,30) {
    $name = @{10='ubuntu-control';20='ubuntu-cicd';30='ubuntu-production'}[$node]
    Test-LabCondition "SSH + UFW .$node" {
        $info = @(Invoke-LabSsh $node 'hostname; sudo -n ufw status | head -n 1')
        if ($info[0] -ne $name) { throw "Expected $name" }
        if ($info -notcontains 'Status: active') { throw 'UFW is not active' }
        "$name, UFW active"
    }
}

Test-LabCondition 'Ansible' {
    $lines = Invoke-LabSsh 10 'ANSIBLE_NOCOLOR=1 ansible -i ~/inventory.ini all -m ping -o'
    foreach ($name in 'ubuntu-control','ubuntu-cicd','ubuntu-production') {
        if (!($lines -match ("^$name \| SUCCESS.*pong"))) { throw "No pong from $name" }
    }
    '3 hosts returned pong'
}
Test-LabCondition 'Gitea repository' {
    $files = Read-LabPage 'http://192.168.56.20:3000/api/v1/repos/developer/deployflow/contents?ref=main' | ConvertFrom-Json
    foreach ($item in 'Dockerfile','index.html','server.py') {
        if ($files.name -notcontains $item) { throw "Missing $item" }
    }
    'main contains 3 application files'
}
Test-LabCondition 'Jenkins login' {
    $page = Read-LabPage 'http://192.168.56.20:8080/login'
    if ($page -notmatch 'j_spring_security_check|Jenkins') { throw 'Unexpected page' }
    'HTTP 200'
}
Test-LabCondition 'Jenkins agent and latest build' {
    Invoke-LabSsh 20 @'
python3 - <<'PY'
from pathlib import Path
import requests
s = requests.Session()
s.trust_env = False
s.auth = ('labadmin', (Path.home()/'.config/deployflow-lab/jenkins-admin').read_text().strip())
def read(path, fields):
    r = s.get('http://192.168.56.20:8080/'+path+'/api/json', params={'tree': fields}, timeout=12)
    r.raise_for_status()
    return r.json()
agent = 'df-docker-agent'
if read('computer/'+agent, 'offline')['offline']:
    raise SystemExit('Agent offline')
b = read('job/Agent-Build-Check/lastBuild','number,result,builtOn')
if b['result'] != 'SUCCESS' or b['builtOn'] != agent:
    raise SystemExit('Check the latest Agent-Build-Check result and node')
print(agent, 'online, Agent-Build-Check #' + str(b['number']), b['result'])
PY
'@
}
Test-LabCondition 'CI services and Git access' {
    Invoke-LabSsh 20 @'
for unit in docker df-docker df-agent df-web-guard; do systemctl is-active --quiet "$unit" || exit 1; done
sudo -n nft list table inet df_web_guard >/dev/null
sudo -n docker exec jenkins git ls-remote --exit-code http://gitea:3000/developer/deployflow.git refs/heads/main | cut -c1-7
sudo -n docker exec jenkins curl -fsS --max-time 10 http://192.168.56.30/health | python3 -c 'import json,sys; sys.exit(json.load(sys.stdin)["status"] != "ok")'
echo 'Jenkins can reach Gitea and production'
'@
}
Test-LabCondition 'Production container and Nginx' {
    Invoke-LabSsh 30 @'
systemctl is-active --quiet nginx
systemctl is-active --quiet docker
sudo -n nginx -t -q
sudo -n docker inspect deployflow | python3 -c '
import json,sys
c=json.load(sys.stdin)[0]
if not c["State"]["Running"]: sys.exit("Container stopped")
if c["Config"]["User"]!="10001:10001": sys.exit("Unexpected runtime user")
if c["NetworkSettings"]["Ports"]["8765/tcp"] != [{"HostIp":"127.0.0.1","HostPort":"8765"}]: sys.exit("Unexpected port binding")
if c["HostConfig"]["RestartPolicy"]["Name"]!="unless-stopped": sys.exit("Restart policy changed")
print(c["Config"]["Image"],"running, localhost only")'
'@
}
Test-LabCondition 'Production website' {
    $page = Read-LabPage 'http://192.168.56.30/'
    if ($page -notmatch 'DeployFlow' -or !$page.Contains("<span id=`"version`">$ExpectedVersion</span>")) { throw 'Unexpected page or version' }
    "HTTP 200, DeployFlow $ExpectedVersion"
}
Test-LabCondition 'Production /health' {
    $data = Read-LabPage 'http://192.168.56.30/health' | ConvertFrom-Json
    if ($data.status -ne 'ok' -or $data.version -ne $ExpectedVersion) { throw "Received $($data.status), version $($data.version)" }
    "HTTP 200, status ok, version $ExpectedVersion"
}
Write-Host "Result: $passed passed, $failed failed"
if ($failed) { exit 1 }
exit 0
