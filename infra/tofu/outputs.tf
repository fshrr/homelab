output "claude_code" {
  description = "Claude Code workstation VM"
  value = {
    name  = proxmox_cloned_vm.claude_code.name
    vm_id = proxmox_cloned_vm.claude_code.id
    node  = proxmox_cloned_vm.claude_code.node_name
  }
}

output "apps" {
  description = "Debian apps VM; ipv4 comes from the guest agent once it boots"
  value = {
    name  = module.apps.name
    vm_id = module.apps.vm_id
    ipv4  = module.apps.ipv4
  }
}
