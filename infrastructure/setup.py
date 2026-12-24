import io,sys,subprocess as sp,pathlib as pl,re,time
sys.path.insert(0,'tools')
import pycdlib
P=pl.Path
def v(*a):
 return sp.check_output([r'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe',*map(str,a)],text=True)
hosts = [('control',10,2048),('cicd',20,4096),('production',30,2048)]
if not P('base.vdi').is_file() or not P('labkey.pub').is_file():
 raise SystemExit("Provide base.vdi and labkey.pub in a fresh lab directory")
existing = v('list','vms')
for role,_,_ in hosts:
 if f'"ubuntu-{role}"' in existing or P(role+'.iso').exists() or P(role+'.vdi').exists():
  raise SystemExit("Existing lab detected. No changes made.")
for role,n,ram in hosts:
 name='ubuntu-'+role
 if '"'+name+'"' not in v('list','vms'):
  v('createvm','--name',name,'--ostype','Ubuntu_64','--register')
  for ctl,typ in [('SATA','sata'),('IDE','ide')]:
   v('storagectl',name,'--name',ctl,'--add',typ)
 info=v('showvminfo',name,'--machinereadable')
 if 'VMState="poweroff"' not in info: continue
 v('modifyvm',name,'--memory',ram,'--cpus',2 if role=='control' else 1,'--nic1','nat','--nic2','hostonly','--hostonlyadapter2','VirtualBox Host-Only Ethernet Adapter','--boot1','disk','--boot2','none','--ostype','Ubuntu_64','--ioapic','on')
 info=v('showvminfo',name,'--machinereadable')
 macs=[":".join(re.findall("..",x.lower())) for x in re.findall(r'macaddress[12]="(\w+)"',info)]
 iso=pycdlib.PyCdlib()
 iso.new(vol_ident='cidata',rock_ridge='1.09',joliet=3)
 data={'meta-data':f'instance-id: {name}-01\nlocal-hostname: {name}\n','user-data':f"""#cloud-config
ssh_pwauth: false
users:
  - name: ubuntu
    groups: [sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
      - {P('labkey.pub').read_text().strip()}
""",'network-config':f"""version: 2
ethernets:
  wan:
    match:
      macaddress: "{macs[0]}"
    dhcp4: true
  lab:
    match:
      macaddress: "{macs[1]}"
    addresses: [192.168.56.{n}/24]
"""}
 for i,(key,val) in enumerate(data.items()):
  b=val.encode()
  iso.add_fp(io.BytesIO(b),len(b),iso_path=f'/DATA{i}.;1',rr_name=key,joliet_path='/'+key)
 seed=P(role+'.iso').absolute()
 iso.write(str(seed));iso.close()
 disk=P(role+'.vdi').absolute()
 if not disk.exists():v('clonemedium','disk',P('base.vdi').absolute(),disk,'--format','VDI')
 for ctl,kind,path in [('IDE','dvddrive',seed),('SATA','hdd',disk)]:
  v('storageattach',name,'--storagectl',ctl,'--port',0,'--device',0,'--type',kind,'--medium',path)
 print(v('startvm',name,'--type','headless'),flush=True)
