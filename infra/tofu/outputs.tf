output "claude_code" {
  description = "Claude Code workstation VM"
  value = {
    name  = proxmox_cloned_vm.claude_code.name
    vm_id = proxmox_cloned_vm.claude_code.id
    node  = proxmox_cloned_vm.claude_code.node_name
  }
}
