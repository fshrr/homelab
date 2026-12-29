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
| 113 | codebench01 (`cb01`) | `codebench01.tf` | 4 vCPU (host), 8 GB, 40 GB on `vms1` | Remote Claude Code + Codex workstation over Tailscale SSH |

Template 9000 has no guest agent, so tofu cannot report the VM's IP. Find it on the node from the clone's MAC:

```bash
ssh met 'ip -4 neigh show dev vmbr0 | grep -i "$(qm config 113 | sed -n "s/.*virtio=\([^,]*\),.*/\1/p")"'
```

Then run the matching Ansible playbook with `-e ansible_host=<ip>` on the first run.
