output "codebench01" {
  description = "Claude Code + Codex workstation VM (cb01)"
  value = {
    name  = proxmox_cloned_vm.codebench01.name
    vm_id = proxmox_cloned_vm.codebench01.id
    node  = proxmox_cloned_vm.codebench01.node_name
  }
}
