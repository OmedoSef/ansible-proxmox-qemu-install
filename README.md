# Install-Proxmox

Provisions a QEMU/KVM VM running the latest stable Debian release (cloud
image + cloud-init via `virt-install`/libvirt) and converts it into a
Proxmox VE host, entirely in Ansible, following the official Proxmox wiki
method
([Install Proxmox VE on Debian](https://pve.proxmox.com/wiki/Install_Proxmox_VE_on_Debian)).

## Prerequisites

On the host machine (the one that will run the VM), the system packages for
QEMU/libvirt and Python's `venv` module:

```bash
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients virtinst \
    cloud-image-utils python3-venv
sudo usermod -aG libvirt,kvm "$USER"   # then log back in
```

Ansible itself is installed into a local virtualenv (see below), not at the
system level.

- Hardware virtualization enabled in the BIOS/UEFI (VT-x/AMD-V).
- For Proxmox to be able to start its own VMs inside this VM (nested
  virtualization), enable nested virtualization on the host:
  ```bash
  # Intel
  echo "options kvm_intel nested=Y" | sudo tee /etc/modprobe.d/kvm-nested.conf
  # AMD
  echo "options kvm_amd nested=1" | sudo tee /etc/modprobe.d/kvm-nested.conf
  ```
  then reload the module (`sudo modprobe -r kvm_intel && sudo modprobe kvm_intel`, adjust for your CPU) or reboot the host.
- An existing SSH public key (`~/.ssh/id_ed25519.pub` or `~/.ssh/id_rsa.pub`).

## Architecture

Everything is in Ansible, no bash scripts involved:

- [`ansible/provision.yml`](ansible/provision.yml) — play on `localhost`
  that downloads the Debian cloud image (with SHA512 checksum
  verification), creates the VM via `virt-install`, waits for SSH, then
  dynamically registers the VM in the `proxmox` group (`add_host` module)
  and writes a persistent `inventory.ini`.
- [`ansible/playbook.yml`](ansible/playbook.yml) — play on the `proxmox`
  group that converts the Debian VM into Proxmox VE (repo, packages,
  `vmbr0` bridge, reboot into the PVE kernel).
- [`ansible/site.yml`](ansible/site.yml) — chains the two plays above into
  a single command.
- [`ansible/destroy.yml`](ansible/destroy.yml) — removes the VM and the
  generated local files.

`virt-install`/`qemu-img`/`cloud-localds` are still invoked via
`command`/`shell` tasks (there is no native Ansible module to create a full
libvirt domain with cloud-init), but everything else (templating,
checksum-verified downloads, waiting for SSH, dynamic inventory) uses
idiomatic Ansible modules (`get_url`, `template`, `wait_for`, `add_host`...).

## Usage

1. Create the virtualenv (ansible-core):

   ```bash
   ./bootstrap.sh
   source .venv/bin/activate
   ```

   Only needs to be re-run to recreate the environment; `source
   .venv/bin/activate` is enough for every new shell session after that.

2. Do everything in one command (create the VM + convert to Proxmox VE):

   ```bash
   cd ansible
   ansible-playbook site.yml
   ```

   Or step by step:

   ```bash
   cd ansible
   ansible-playbook provision.yml                  # creates the Debian VM
   ansible-playbook -i inventory.ini playbook.yml   # converts it to Proxmox VE
   ```

   (`provision.yml` generates `inventory.ini`; it's only needed to re-run
   `playbook.yml` on its own against an already-provisioned VM, without
   going through `site.yml` again.)

   Options via environment variables (default values in parentheses):
   `VM_NAME` (proxmox-vm), `VM_RAM_MB` (4096), `VM_VCPUS` (4),
   `VM_DISK_GB` (32), `VM_NETWORK` (default, libvirt network name),
   `CLOUDINIT_USER` (debian), `SSH_PUBKEY` (auto-detected),
   `DEBIAN_CODENAME`/`DEBIAN_VERSION` (auto-detected from the current
   Debian stable release), `LIBVIRT_URI` (qemu:///system). Also
   overridable via `-e` on `ansible-playbook` (e.g. `-e vm_ram_mb=8192`).

   At the end, the Proxmox web interface is available at
   `https://<vm-ip>:8006`.

## Cleanup

```bash
cd ansible
ansible-playbook destroy.yml
```

Removes the libvirt VM and the generated files (disk, cloud-init seed,
inventory). The downloaded Debian cloud image stays cached in `build/` to
speed up the next creation.

## Notes

- The `vmbr0` network is configured for DHCP by default. If the VM's IP
  address changes after the reboot (new DHCP lease following the interface
  change), update `ansible/inventory.ini` before re-running `playbook.yml`.
- The default repository channel is `pve-no-subscription` (free, no
  subscription required), configurable via `pve_repo_channel` in
  `ansible/group_vars/all.yml`.
