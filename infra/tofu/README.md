# OpenTofu

Creates VMs on the Proxmox node `methionine` with `bpg/proxmox`. Templates are built by hand (`proxmox-cloud-template` skill) and referenced by VMID; tofu owns clones only. System configuration happens afterwards in `infra/ansible/`.

State is local for now (gitignored).

## Run

Provider credentials live in Infisical at `/proxmox` (`TF_VAR_proxmox_endpoint`, `TF_VAR_proxmox_api_token`). TLS is verified: the endpoint must be `https://methionine.fenrir-cardassian.ts.net:8006/`, which matches the Tailscale cert that `infra/ansible/playbooks/proxmox.yml` keeps renewed. An IP address fails verification. Plain `infisical run` reads path `/` and injects nothing, so always pass the path:

```bash
cd infra/tofu
infisical login            # once per machine
tofu init
infisical run --path=/proxmox -- tofu plan
infisical run --path=/proxmox -- tofu apply
```

## VMs

| VMID | Name | File | Spec | Purpose |
|---|---|---|---|---|
| 113 | claude-code | `claude-code.tf` | 4 vCPU (host), 8 GB, 40 GB on `vms1` | Remote Claude Code workstation over Tailscale SSH |
| 115 | apps | `apps.tf` (`modules/vm`) | 4 vCPU (host), 8 GB; 20 GB root, 32 GB appdata, 200 GB downloads on `vms1`; virtiofs `media` → `/guanine/media` | Arr stack, Homepage, TSDProxy |

New VMs go through `modules/vm` (see `apps.tf`); it clones a template, sets cpu `host`, `on_boot`, the guest agent and NVMe disks. Template 9001 (Debian 13) has the guest agent, so `tofu output` reports the IP.

Template 9000 has no guest agent, so tofu cannot report claude-code's IP. Find it on the node from the clone's MAC:

```bash
ssh met 'ip -4 neigh show dev vmbr0 | grep -i "$(qm config 113 | sed -n "s/.*virtio=\([^,]*\),.*/\1/p")"'
```

Then run the matching Ansible playbook with `-e ansible_host=<ip>` on the first run.
