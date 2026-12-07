---
name: provisioning-vms
description: Use when creating a VM from a Proxmox cloud-init template with OpenTofu (bpg/proxmox), or when a cloned VM misbehaves — apply hangs waiting for guest agent, no IP output, wrong cloud-init user/key, unexpected inherited devices, or tofu wants to rebuild the clone. Covers proxmox_cloned_vm vs the legacy clone block.
---

# Provisioning VMs

**REQUIRED BACKGROUND:** proxmox-cloud-template skill — how the source template is built and which defaults (user, SSH key, DHCP, guest agent) are baked into it.

## Overview

Templates live **outside** tofu state: built by hand via the template skill, referenced by numeric `source_vm_id`. Tofu owns clones only. A **full clone** copies the disks — after apply it has no runtime dependency on the template (delete template, clone keeps running) — but the template must exist whenever tofu re-creates the VM. A **linked clone** (`full = false`) references the template's base disk forever: template pinned, same storage, thin-capable storage only.

Provider: `bpg/proxmox` (see `infra/tofu/versions.tf`).

## Picking the resource

| Need | Resource |
|---|---|
| Clone that trusts template defaults (user/key/DHCP baked in) | `proxmox_cloned_vm` (default choice) |
| Per-VM cloud-init: static IP, different user/keys, DNS | `proxmox_virtual_environment_vm` + `clone {}` block |

**`proxmox_cloned_vm` is experimental and manages only a subset of config.** It does NOT manage cloud-init, guest agent, BIOS/machine, boot order, EFI/TPM, or passthrough devices — all inherited from the template. If you need to override any of those per-VM, use the legacy resource.

## Default pattern: `proxmox_cloned_vm`

Attribute-map syntax (`=`), not blocks. Only attributes you set are managed; everything else inherits from the template and tofu leaves it alone.

```terraform
resource "proxmox_cloned_vm" "code_box" {
  node_name = var.proxmox_node
  name      = "code-box"          # becomes cloud-init hostname
  id        = 112                 # VMID; omit to let Proxmox auto-assign
  tags      = ["tofu"]

  clone = {
    source_vm_id     = 9000       # template registry: proxmox-cloud-template skill
    full             = true
    target_datastore = "adenine"  # optional; omit = same storage as template
  }

  cpu    = { cores = 4, type = "host" }
  memory = { size = 4096 }

  # Manage the NIC only if it must differ from the template
  # network = { net0 = { bridge = var.proxmox_bridge, model = "virtio" } }

  # Grow root disk (templates from the template skill use scsi0; grow only — shrink impossible)
  # disk = { scsi0 = { size_gb = 32 } }

  stop_on_destroy = true
  # delete = { disk = ["ide3"] }  # drop devices inherited from the template
}

output "code_box_id" { value = proxmox_cloned_vm.code_box.id }
```

User, SSH key, and DHCP come from the template's `--ciuser/--sshkeys/--ipconfig0` — set them there (template skill step 5).

## Fallback: legacy resource with per-VM cloud-init

```terraform
resource "proxmox_virtual_environment_vm" "code_box" {
  name      = "code-box"
  vm_id     = 112
  node_name = var.proxmox_node

  clone {
    vm_id = 9000
    full  = true
  }

  agent {
    enabled = true                # false if the template lacks qemu-guest-agent!
  }
  stop_on_destroy = true

  cpu {
    cores = 4
    type  = "host"
  }
  memory {
    dedicated = 4096
  }
  network_device {
    bridge = var.proxmox_bridge
  }

  initialization {
    datastore_id = "adenine"      # replaces the inherited cloud-init drive
    ip_config {
      ipv4 {
        address = "192.168.2.150/24"
        gateway = "192.168.2.1"
      }
    }
    user_account {
      username = "fahim"
      keys     = [var.ssh_public_key]
    }
  }
}
```

## Gotchas

| Symptom | Cause / fix |
|---|---|
| Apply hangs, then "error waiting for agent" | Template has no qemu-guest-agent (check registry in template skill). `agent { enabled = false }`, or rebuild template with agent baked in. `proxmox_cloned_vm` doesn't manage agent at all — inherits template setting. |
| `ipv4_addresses` output empty/fails | Needs a *running* agent in the guest. Index is per-interface: `ipv4_addresses[1][0]` skips `lo`. |
| Wrong user / key on clone | `proxmox_cloned_vm` can't set cloud-init: fix template defaults, or switch to legacy resource with `initialization`. |
| Plan wants to destroy/recreate on template rebuild | `source_vm_id` unchanged is fine; recreating template under a *new* VMID means updating `source_vm_id` → forces replacement. Plan clone rebuilds deliberately. |
| Need VM's IP from tofu | `proxmox_cloned_vm` exposes no `ipv4_addresses` — use the legacy resource with a working agent, or DHCP reservation / DNS. |
| Extra disks appear as the wrong `/dev/sdX` in the guest | The kernel doesn't enumerate in slot order (scsi2 came up as `sdb`). Address disks as `/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsiN` |
| Changing a disk's `datastore_id` shuts the VM down for a long time | bpg moves the disk offline and copies every block, even empty ones. For a scratch disk, skip tofu: `qm set <id> --scsiN <store>:<GB>,...` (old one becomes `unusedN`), start, `qm disk unlink --idlist unusedN`, then `tofu apply -refresh-only`. Ansible formats the blank disk (`resizefs` grows an enlarged one) |
| Linked clone refuses storage | `full = false` needs thin-capable storage shared with template; full clone anywhere. |
| Destroy hangs on running VM | Set `stop_on_destroy = true` (both resources). |
| VM stopped after every host reboot | Proxmox `stopall`s guests on shutdown and only restarts `onboot: 1` ones. `proxmox_cloned_vm` can't set it: `qm set <vmid> --onboot 1` (legacy resource: `on_boot = true`). |
| Static IP needed but using `proxmox_cloned_vm` | Not supported there; legacy resource `initialization.ip_config`, or `qm set <vmid> --ipconfig0 ip=...` out-of-band (drifts outside tofu). |

## Homelab conventions

Node `methionine`; vars `proxmox_node`, `proxmox_bridge` in `infra/tofu/variables.tf`. VMIDs: 9000–9099 templates (registry in proxmox-cloud-template skill), 100–199 VMs. Current template 9000 (`ubuntu-cloud-26-04`) has **no guest agent** — agent-dependent features fail until it's rebuilt.

Ansible post-provisioning: one playbook per VM group in `infra/ansible/playbooks/` (e.g. `claude-code.yml` for VM 113). No guest agent ⇒ find the DHCP IP via ping sweep + `ip neigh` on the node, then first run with `-e ansible_host=<ip>`; later runs use the MagicDNS name in `inventory/hosts.yml`.

**New VMs use `infra/tofu/modules/vm`** (legacy resource: cpu host, `on_boot`, agent, NVMe disks, optional data disks and virtiofs). Add a `module` block, then a playbook that imports `playbooks/baseline.yml`. The module ignores `initialization`, so user/key/DHCP come from the template.

Local state lives only in the main checkout (`infra/tofu/terraform.tfstate`). From a worktree: `tofu plan -state=<main checkout>/infra/tofu/terraform.tfstate`.

Existing tofu VMs: 113 `claude-code` (`claude-code.tf`, `proxmox_cloned_vm`, 4c/8G/40G on vms1); 115 `apps` (`apps.tf`, module, Debian 9001, 4c/8G, 20G root + 32G appdata + 200G downloads on vms1, virtiofs `media`).
