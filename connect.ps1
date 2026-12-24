param(
    [ValidateSet('control', 'cicd', 'production')]
    [string]$Server = 'control'
)
$address = @{ control = 10; cicd = 20; production = 30 }
$lab = Join-Path $env:LOCALAPPDATA 'LinuxExamLab'
$key = Join-Path $lab 'labkey'
$hostsFile = Join-Path $lab 'known_hosts'
ssh.exe -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$hostsFile" -i $key "ubuntu@192.168.56.$($address[$Server])"
