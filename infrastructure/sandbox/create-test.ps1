$ErrorActionPreference = "Stop"
$v = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
$name = $env:TEST_NAME
$id = $env:TEST_UUID
$expected = Join-Path $env:LOCALAPPDATA "LinuxExamLab\tofu-vbox-test"
if ($PWD.Path -ne $expected -or $name -ne "df-tofu-sandbox" -or $id -ne "3c94c42d-9fd5-4bdb-a4c1-8d3d301584cf") { throw "Invalid test target" }
function Invoke-TestVBox {
    & $v @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage failed: $($args[0])" }
}
$existing = Invoke-TestVBox list vms
$folder = Join-Path $expected $name
if ($existing -match $name -or $existing -match $id -or (Test-Path $folder)) { throw "Target already exists" }
$base = Join-Path $env:LOCALAPPDATA "LinuxExamLab\base.vdi"
$info = Invoke-TestVBox showmediuminfo disk $base
if (!($info -match "3914543d-7c53-447d-aa34-7c655ccd9253")) { throw "Wrong base disk" }
$disk = Join-Path $folder "sandbox.vdi"
Invoke-TestVBox createvm --name $name --uuid $id --basefolder $expected --ostype Ubuntu_64 --register
Invoke-TestVBox modifyvm $id --memory 1024 --cpus 1 --nic1 none --nic2 none --boot1 disk --boot2 none --boot3 none --boot4 none --ioapic on
Invoke-TestVBox storagectl $id --name SATA --add sata --portcount 1
Invoke-TestVBox clonemedium disk $base $disk --format VDI
Invoke-TestVBox storageattach $id --storagectl SATA --port 0 --device 0 --type hdd --medium $disk
