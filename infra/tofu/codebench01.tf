# codebench01 (cb01), remote Claude Code + Codex workstation: a full clone of the
# Ubuntu cloud template, reached over Tailscale SSH. Post-provisioning (hardening, Tailscale, Node,
# Claude Code, Codex, dotfiles) is infra/ansible/playbooks/codebench.yml.
#
# cpu.type = "host" is mandatory: the kvm64 default hides AVX2 and Claude Code's
# Bun binary spins forever. User (fahim), SSH key and DHCP are inherited from
# template 9000 (proxmox-cloud-template skill).
#
# Start on host boot is set out-of-band (`qm set 113 --onboot 1`): proxmox_cloned_vm
# has no onboot attribute, and without it a host reboot leaves the VM stopped.
resource "proxmox_cloned_vm" "codebench01" {
  node_name = var.proxmox_node
  name      = "codebench01" # cloud-init hostname
  id        = 113
  tags      = ["tofu", "dev"]

  clone = {
    source_vm_id     = var.cloud_template_vm_id
    full             = true
    target_datastore = var.vm_datastore # template lives on adenine (dir, ~60G); VM disks go on vms1
  }

  cpu    = { cores = 4, type = "host" }
  memory = { size = 8192 }

  # Template root is 3.5G; cloud-init growpart expands the fs into this on first boot.
  disk = { scsi0 = { size_gb = 40 } }

  stop_on_destroy = true
}

# Renamed from claude-code; keeps the existing VM instead of destroy + create.
moved {
  from = proxmox_cloned_vm.claude_code
  to   = proxmox_cloned_vm.codebench01
}
