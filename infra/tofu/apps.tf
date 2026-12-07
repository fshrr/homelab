# Debian apps VM: arr stack, downloaders, small apps (no GPU). Replaces bromine.
# Configured by infra/ansible/playbooks/apps.yml. Plan: docs/plans/apps-vm.md.

# Host directory shared into the VM with virtiofs. Mount tag in the guest = "media".
resource "proxmox_hardware_mapping_dir" "media" {
  name    = "media"
  comment = "guanine media libraries (managed by tofu)"
  map = [{
    node = var.proxmox_node
    path = "/guanine/media"
  }]
}

module "apps" {
  source = "./modules/vm"

  name           = "apps"
  vm_id          = 115
  node_name      = var.proxmox_node
  template_vm_id = var.debian_template_vm_id
  datastore      = var.vm_datastore
  bridge         = var.proxmox_bridge

  cores        = 4
  memory_mb    = 8192
  root_disk_gb = 20

  data_disks = {
    scsi1 = { size_gb = 32 } # /mnt/docker: every app's config (NVMe)
    # /mnt/downloads: plain-LVM storage on its own 250G SSD. Recreate striped (-i 2) when the second SSD arrives.
    scsi2 = { size_gb = 230, datastore = "downloads" }
  }

  virtiofs_mappings = [proxmox_hardware_mapping_dir.media.name]
  tags              = ["apps"]
}
