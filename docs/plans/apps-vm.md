# Debian apps VM — Plan

**Date:** 2026-12-05
**Status:** In Progress
**Spec:** [OpenTofu IaC](../spikes/opentofu-iac.md)
**Decisions:** —

## Goal

Replace bromine, the old Docker host, with one Debian 13 VM on `methionine` that runs the non-GPU apps: the arr stack, downloaders, Karakeep, Actual Budget, Omnitools, Homepage and Restic. Every VM is created the same way: template → tofu module → Ansible baseline playbook + a purpose playbook. That retires `scripts/vm_deb_start.sh`.

## Architecture

- **Template:** Debian 13 cloud image, VMID 9001, with qemu-guest-agent baked in (the genericcloud image lacks it), so tofu can read the VM's IP.
- **Tofu:** a shared `modules/vm` (cpu `host`, disks on `vms1`, `on_boot`, agent, optional data disks and virtiofs). One `module` block per VM. It uses `proxmox_virtual_environment_vm`, because `proxmox_cloned_vm` can't set onboot, the agent or IP output.
- **Ansible:** a shared `baseline.yml` (base, hardening, ssh, firewall, tailscale) plus `apps.yml` (docker, data disk at `/mnt/docker`, media mounts, compose stacks).
- **Storage** (all VM disks on the NVMe, `vms1`):
  - `/mnt/docker` (32 GB): every app's config. Not NFS: the arr apps use SQLite, which corrupts over NFS.
  - `/mnt/downloads` (230 GB): download scratch on its own 250 GB SSD (plain-LVM storage `downloads`), so unpacking doesn't hammer the RAIDZ HDDs. Imports move finished files to the pool. When the second SSD arrives, add it to the VG and recreate the disk striped (`lvcreate -i 2`).
  - `/mnt/media`: `/guanine/media` shared with virtiofs (directory mapping `media`). UID 1001 owns the libraries, matching PUID.
- **Access:** TSDProxy gives each GUI app `https://<name>.fenrir-cardassian.ts.net`. No host ports are published, because Docker-published ports bypass UFW.
- **Networks:** `arr` (apps talk by container name), `tsdproxy` (every GUI app), `docker-socket-proxy` (read-only Docker API for Homepage and TSDProxy).

## Stacks

| Stack | First boot | Data |
|---|---|---|
| arr (Radarr, Radarr 4K, Sonarr, Bazarr, Prowlarr, Profilarr, Seerr, SABnzbd) | On | Fresh; Library Import from existing media |
| Gluetun + qBittorrent | Off (`--profile torrent`) until VPN credentials exist | Fresh |
| FlareSolverr | Off (`--profile flaresolverr`) | None |
| tsdproxy, docker-socket-proxy, homepage | On | Homepage config is in the repo (`docker/homepage/conf/`) |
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
- [x] Merge `infra/claude-code-vm` (fshrr/homelab#28)
- [x] Merge the stack cleanup + TSDProxy (fshrr/homelab#29)

### Task 2: Template + tofu module
- [x] Debian 13 template 9001 (guest agent baked in)
- [x] `infra/tofu/modules/vm`; VM 115 `apps` with appdata + downloads disks and virtiofs `media`
- [ ] tofu writes the Ansible inventory (today: `tofu output apps` + `inventory/hosts.yml`)

### Task 3: Ansible
- [x] `baseline.yml`; `apps.yml` with `docker` + `apps_host` (disks, mounts, dirs, networks, stack sync, `.env`, compose up). Idempotent.
- [ ] Move `t3code.yml` and `claude-code.yml` onto `baseline.yml`
- [ ] Retire `scripts/vm_deb_start.sh` and `scripts/docker_networks.sh`

### Task 4: Bring-up
- [x] Arr stack, Homepage, docker-socket-proxy running on `apps` (2026-12-05); VM on the tailnet as `apps`
- [x] TSDProxy running on the existing reusable `TS_AUTHKEY` (2026-12-05). Already-registered app devices survive the key's expiry; a new app needs a fresh key in Infisical `/tailscale`.
- [ ] Optional: Tailscale OAuth client (`TS_OAUTH_CLIENT_ID`, `TS_OAUTH_CLIENT_SECRET` in `/tailscale`) so new apps never need a key rotation; the role prefers it automatically
- [x] SABnzbd reachable through TSDProxy: the role sets `host_whitelist` and adds the tailnet range (100.64.0.0/10) to `local_ranges` in `sabnzbd.ini`
- [ ] Library Import in Radarr, Radarr 4K and Sonarr; set up Seerr against Jellyfin
- [ ] Rotate the Privado VPN credentials, store as `OPENVPN_USER`/`OPENVPN_PASSWORD` in Infisical `/arr`, re-run with both paths to start the `torrent` profile: `infisical run --path=/tailscale -- infisical run --path=/arr -- ansible-playbook playbooks/apps.yml`
- [ ] Copy Karakeep; reindex
- [x] `guanine` DEGRADED: a loose cable on one disk (dropped out 2026-11-27). Reseated 2026-12-06; resilvered with 0 errors, SMART OK.

## Deferred

- **Restic:** the hostname and repo still say `bromine`. Choose a new repo path before enabling it. `rclone.conf` still holds Mega credentials in git.
- **Pinned image versions + Renovate:** most images float on `latest`.
- **Static IP:** the VM uses DHCP; Ansible reaches it by MagicDNS name. Add a DHCP reservation for 192.168.2.136 if LAN access matters.
