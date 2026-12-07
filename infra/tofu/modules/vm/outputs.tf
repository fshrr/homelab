output "vm_id" {
  value = proxmox_virtual_environment_vm.this.vm_id
}

output "name" {
  value = proxmox_virtual_environment_vm.this.name
}

# Index 0 is lo; the guest agent reports interfaces in order, so pick the first
# non-loopback IPv4 instead of relying on a fixed index.
output "ipv4" {
  value = try([
    for addr in flatten(proxmox_virtual_environment_vm.this.ipv4_addresses) : addr
    if !startswith(addr, "127.")
  ][0], null)
}
