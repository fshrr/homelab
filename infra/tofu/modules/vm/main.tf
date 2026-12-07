# One VM, built the same way every time: full clone of a cloud-init template with the
# settings that bit us before baked in (cpu host, start on boot, guest agent, NVMe disks).
# User, SSH key and DHCP come from the template's cloud-init defaults; Ansible does the rest.
resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  vm_id     = var.vm_id
  node_name = var.node_name
  tags      = sort(distinct(concat(["tofu"], var.tags)))

  clone {
    vm_id        = var.template_vm_id
    full         = true
    datastore_id = var.datastore
  }

  # kvm64 (the Proxmox default) hides AVX2 etc.; some binaries (Bun) hang without it.
  cpu {
    cores = var.cores
    type  = "host"
  }

  memory {
    dedicated = var.memory_mb
  }

  # Without on_boot a host reboot leaves the VM stopped.
  on_boot         = true
  stop_on_destroy = true

  # Templates from the proxmox-cloud-template skill ship qemu-guest-agent (except 9000).
  agent {
    enabled = true
  }

  network_device {
    bridge = var.bridge
  }

  disk {
    interface    = "scsi0"
    datastore_id = var.datastore
    size         = var.root_disk_gb
    file_format  = "raw"
    discard      = "on"
    ssd          = true
  }

  dynamic "disk" {
    for_each = var.data_disks
    content {
      interface    = disk.key
      datastore_id = coalesce(disk.value.datastore, var.datastore)
      size         = disk.value.size_gb
      file_format  = "raw"
      discard      = "on"
      ssd          = true
      # App data is backed up by restic, not vzdump.
      backup = false
    }
  }

  dynamic "virtiofs" {
    for_each = var.virtiofs_mappings
    content {
      mapping = virtiofs.value
      cache   = "auto"
    }
  }

  lifecycle {
    # The template's cloud-init drive and serial console are inherited; don't fight them.
    ignore_changes = [initialization]
  }
}
