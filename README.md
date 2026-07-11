# Install-Proxmox

Provisionne une VM QEMU/KVM avec la derniere version stable de Debian
(image cloud + cloud-init via `virt-install`/libvirt) et la convertit en
hote Proxmox VE, le tout en Ansible pur, selon la methode officielle du
wiki Proxmox
([Install Proxmox VE on Debian](https://pve.proxmox.com/wiki/Install_Proxmox_VE_on_Debian)).

## Prerequis

Sur la machine hote (celle qui va faire tourner la VM), les paquets systeme
pour QEMU/libvirt et le module `venv` de Python :

```bash
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients virtinst \
    cloud-image-utils python3-venv
sudo usermod -aG libvirt,kvm "$USER"   # puis se reconnecter
```

Ansible lui-meme s'installe dans un virtualenv local (voir ci-dessous), pas
au niveau systeme.

- Virtualisation materielle activee dans le BIOS/UEFI (VT-x/AMD-V).
- Pour que Proxmox puisse lui-meme demarrer des VMs a l'interieur de cette
  VM (virtualisation imbriquee), active la virtualisation imbriquee sur
  l'hote :
  ```bash
  # Intel
  echo "options kvm_intel nested=Y" | sudo tee /etc/modprobe.d/kvm-nested.conf
  # AMD
  echo "options kvm_amd nested=1" | sudo tee /etc/modprobe.d/kvm-nested.conf
  ```
  puis recharger le module (`sudo modprobe -r kvm_intel && sudo modprobe kvm_intel`, adapter selon le CPU) ou redemarrer l'hote.
- Une cle SSH publique existante (`~/.ssh/id_ed25519.pub` ou `~/.ssh/id_rsa.pub`).

## Architecture

Tout est en Ansible, pas de script bash :

- [`ansible/provision.yml`](ansible/provision.yml) — play sur `localhost` qui
  telecharge l'image cloud Debian (avec verification checksum SHA512), cree
  la VM via `virt-install`, attend le SSH, puis enregistre dynamiquement la
  VM dans le groupe `proxmox` (module `add_host`) et ecrit un
  `inventory.ini` persistant.
- [`ansible/playbook.yml`](ansible/playbook.yml) — play sur le groupe
  `proxmox` qui convertit la VM Debian en Proxmox VE (depot, paquets,
  bridge `vmbr0`, reboot sur le noyau PVE).
- [`ansible/site.yml`](ansible/site.yml) — enchaine les deux plays
  ci-dessus en une seule commande.
- [`ansible/destroy.yml`](ansible/destroy.yml) — supprime la VM et les
  fichiers locaux generes.

`virt-install`/`qemu-img`/`cloud-localds` restent invoques via des taches
`command`/`shell` (il n'existe pas de module Ansible natif pour creer un
domaine libvirt complet avec cloud-init), mais tout le reste (templating,
telechargement avec verification de checksum, attente du SSH, inventaire
dynamique) utilise des modules Ansible idiomatiques (`get_url`, `template`,
`wait_for`, `add_host`...).

## Utilisation

1. Creer le virtualenv (ansible-core) :

   ```bash
   ./bootstrap.sh
   source .venv/bin/activate
   ```

   A relancer uniquement pour recreer l'environnement ; `source
   .venv/bin/activate` suffit ensuite a chaque nouvelle session de shell.

2. Tout faire en une commande (creation de la VM + conversion Proxmox VE) :

   ```bash
   cd ansible
   ansible-playbook site.yml
   ```

   Ou etape par etape :

   ```bash
   cd ansible
   ansible-playbook provision.yml               # cree la VM Debian
   ansible-playbook -i inventory.ini playbook.yml   # convertit en Proxmox VE
   ```

   (`provision.yml` genere `inventory.ini` ; il n'est utile que pour relancer
   `playbook.yml` seul sur une VM deja provisionnee, sans repasser par
   `site.yml`.)

   Options via variables d'environnement (valeurs par defaut entre
   parentheses) : `VM_NAME` (proxmox-vm), `VM_RAM_MB` (4096), `VM_VCPUS` (4),
   `VM_DISK_GB` (32), `VM_NETWORK` (default, nom du reseau libvirt),
   `CLOUDINIT_USER` (debian), `SSH_PUBKEY` (auto-detectee),
   `DEBIAN_CODENAME`/`DEBIAN_VERSION` (auto-detectes depuis la stable
   Debian), `LIBVIRT_URI` (qemu:///system). Egalement surchargeables via
   `-e` sur `ansible-playbook` (ex: `-e vm_ram_mb=8192`).

   A la fin, l'interface web Proxmox est disponible sur
   `https://<ip-de-la-vm>:8006`.

## Nettoyage

```bash
cd ansible
ansible-playbook destroy.yml
```

Supprime la VM libvirt et les fichiers generes (disque, seed cloud-init,
inventaire). L'image cloud Debian telechargee reste en cache dans `build/`
pour accelerer une prochaine creation.

## Notes

- Le reseau `vmbr0` est configure en DHCP par defaut. Si l'adresse IP de la
  VM change apres le redemarrage (nouveau bail DHCP suite au changement
  d'interface), mets a jour `ansible/inventory.ini` avant de relancer
  `playbook.yml`.
- Le canal de depot par defaut est `pve-no-subscription` (gratuit, pas
  d'abonnement necessaire), configurable via `pve_repo_channel` dans
  `ansible/group_vars/all.yml`.
