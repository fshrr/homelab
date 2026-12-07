variable "name" {
  description = "VM name; becomes the cloud-init hostname and the tailnet name"
  type        = string
}

variable "vm_id" {
  description = "VMID (100-199 for VMs)"
  type        = number
}

variable "node_name" {
  description = "Proxmox node"
  type        = string
}

variable "template_vm_id" {
  description = "Cloud-init template to full-clone (registry: proxmox-cloud-template skill)"
  type        = number
}

variable "datastore" {
  description = "Datastore for every disk of the VM (vms1 = NVMe lvmthin)"
  type        = string
}

variable "bridge" {
  description = "Network bridge"
  type        = string
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory_mb" {
  type    = number
  default = 4096
}

variable "root_disk_gb" {
  description = "Root disk (scsi0) size. Grow only: shrinking is impossible"
  type        = number
  default     = 20
}

variable "data_disks" {
  description = "Extra disks, keyed by interface (scsi1, scsi2, ...). Ansible formats and mounts them by that order"
  type = map(object({
    size_gb   = number
    datastore = optional(string) # defaults to var.datastore
  }))
  default = {}
}

variable "virtiofs_mappings" {
  description = "Directory mapping IDs to share into the guest with virtiofs (mount tag = mapping ID)"
  type        = list(string)
  default     = []
}

variable "tags" {
  type    = list(string)
  default = []
}
