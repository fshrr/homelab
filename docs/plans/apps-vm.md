# Debian apps VM — Plan

**Date:** 2026-12-05
**Status:** In Progress
**Spec:** [OpenTofu IaC](../spikes/opentofu-iac.md)
**Decisions:** —

## Goal

Replace bromine, the old Docker host, with one Debian 13 VM on `methionine` that runs the non-GPU apps: the arr stack, downloaders, Karakeep, Actual Budget, Omnitools, Homepage and Restic. Every VM is created the same way: template → tofu module → Ansible baseline playbook + a purpose playbook. That retires `scripts/vm_deb_start.sh`.

## Architecture

- **Template:** Debian 13 cloud image, VMID 9001. It ships qemu-guest-agent, so tofu can read the VM's IP.
- **Tofu:** a shared `modules/vm` (cpu `host`, disks on `vms1`, `on_boot`, agent, optional data disk). VMs are declared in one map. This needs `proxmox_virtual_environment_vm`, because `proxmox_cloned_vm` can't set onboot, the agent or IP output.
- **Ansible:** a shared `baseline.yml` (base, hardening, ssh, firewall, tailscale) plus `apps.yml` (docker, data disk at `/mnt/docker`, media mounts, compose stacks).
- **App data** lives on the VM's own data disk, not NFS. The arr apps use SQLite, which corrupts over NFS. Media stays on `guanine`.
- **Access:** TSDProxy gives each GUI app `https://<name>.fenrir-cardassian.ts.net`. No host ports are published, because Docker-published ports bypass UFW.
- **Networks:** `arr` (apps talk by container name), `tsdproxy` (every GUI app), `docker-socket-proxy` (read-only Docker API for Homepage and TSDProxy).

## Stacks

| Stack | First boot | Data |
|---|---|---|
| arr (Radarr, Radarr 4K, Sonarr, Bazarr, Prowlarr, Profilarr, Seerr, SABnzbd, qBittorrent + Gluetun) | On | Fresh; Library Import from existing media |
| FlareSolverr | Off (`--profile flaresolverr`) | None |
| tsdproxy, docker-socket-proxy, homepage | On | Homepage config is in the repo (`docker/homepage/conf/`) |
| pocketid | Later | Fresh; `data/` and `cache/` must exist as 1001:1001, `ENCRYPTION_KEY` from Infisical |
| karakeep | Later | Copied from bromine (see below) |
| actualbudget, omnitools, restic | Later | Fresh |

## Old data

Bromine's `/mnt/docker` survives at `/guanine/docker` on methionine. Its newest file is from 2026-03-03. The files are owned by `root:100`.

Only Karakeep comes over. Everything else starts fresh:
- **arr:** 9 months stale, and Profilarr now owns the quality profiles. Run Library Import in Radarr, Radarr 4K and Sonarr against the existing media.
- **Overseerr → Seerr:** the old install was set up for Plex. Set Seerr up fresh against Jellyfin (`http://192.168.2.111:8096`).
- **Actual Budget:** barely used.

### Copy Karakeep

Run once, after the VM and its data disk exist and before the karakeep stack first starts. Copy `web/` only: Meilisearch v1.11 data can't be read by v1.55.

```bash
# On methionine, as root (VM address from tofu output)
rsync -aHAX --info=progress2 /guanine/docker/hoarder/web/ fahim@<apps-vm>:/mnt/docker/karakeep/web/
ssh fahim@<apps-vm> 'sudo chown -R 1001:1001 /mnt/docker/karakeep'
```

Then start the stack. In Karakeep go to Admin → Background Jobs and run "Reindex all bookmarks" to rebuild the search index.

The rsync needs SSH from methionine to the VM. If that's not set up, rsync to the Mac and on to the VM, or pipe through `ssh met tar`.

## Tasks

### Task 1: Base branch
- [ ] Commit and merge `infra/claude-code-vm` (tofu scaffolding, claude-code VM and playbook)
- [ ] Merge this branch (stack cleanup, TSDProxy)

### Task 2: Template + tofu module
- [ ] Debian 13 template 9001 (proxmox-cloud-template skill)
- [ ] `infra/tofu/modules/vm`, VM map; tofu writes the Ansible inventory
- [ ] Apps VM with a data disk

### Task 3: Ansible
- [ ] `baseline.yml`; refactor `t3code.yml` and `claude-code.yml` onto it
- [ ] `apps.yml`: docker networks, `/mnt/docker` data disk, media mounts, appdata dirs and ownership (Seerr 1000:1000), arr `.env` and `tsdproxy.yaml` templated from Infisical, `docker compose up` for the arr + infra stacks
- [ ] Retire `scripts/vm_deb_start.sh` and `scripts/docker_networks.sh`

### Task 4: Bring-up
- [ ] Tailscale OAuth client ID + secret in Infisical for TSDProxy
- [ ] Rotate the Privado VPN credentials (they were in git history)
- [ ] SABnzbd: add `sabnzbd.fenrir-cardassian.ts.net` to `host_whitelist`
- [ ] Check qBittorrent loads through Gluetun on the `tsdproxy` network
- [ ] Library Import in Radarr, Radarr 4K and Sonarr; set up Seerr against Jellyfin
- [ ] Copy Karakeep; reindex

## Deferred

- **Restic:** the hostname and repo still say `bromine`. Choose a new repo path before enabling it. `rclone.conf` still holds Mega credentials in git.
- **Pinned image versions + Renovate:** most images float on `latest`.
- **Media mount method** (NFS from guanine vs virtiofs) and **DHCP vs static IP:** decide in Task 2.
