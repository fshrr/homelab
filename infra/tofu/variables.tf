# --- Provider auth (values come from Infisical via `infisical run --path=/proxmox`) ---

variable "proxmox_endpoint" {
  description = "Proxmox API endpoint. Must match the TLS cert: https://methionine.fenrir-cardassian.ts.net:8006/"
  type        = string
}

variable "proxmox_api_token" {
  description = "API token string: tofu@pve!provider=<secret>"
  type        = string
  sensitive   = true
}

# --- Shared placement (defaults match the current infra) ---

variable "proxmox_node" {
  description = "Proxmox node that hosts the VMs"
  type        = string
  default     = "methionine"
}

variable "proxmox_bridge" {
  description = "Network bridge for the VM NICs"
  type        = string
  default     = "vmbr0"
}

variable "vm_datastore" {
  description = "Datastore for VM boot disks (lvmthin)"
  type        = string
  default     = "vms1"
}

variable "debian_template_vm_id" {
  description = "VMID of the Debian 13 cloud-init template (proxmox-cloud-template skill)"
  type        = number
  default     = 9001
}

variable "cloud_template_vm_id" {
  description = "VMID of the cloud-init template clones are made from (proxmox-cloud-template skill)"
  type        = number
  default     = 9000
}
