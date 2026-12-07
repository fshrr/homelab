# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

This is a homelab infrastructure-as-code repository managing Docker Compose services. They used to run on a host named **bromine** (`bromine.fenrir-cardassian.ts.net`), the previous version of the homelab; they are moving to a Debian apps VM on Proxmox provisioned by OpenTofu + Ansible. Access is over Tailscale only: TSDProxy (`docker/tsdproxy/`) gives each app its own tailnet machine at `https://<name>.fenrir-cardassian.ts.net`. Traefik and the public `*.homelab.fahimshahreer.com` routes have been removed.

The repo is being migrated to full IaC. The target stack is Ansible (system config) + OpenTofu with `bpg/proxmox` (LXC provisioning) + Infisical Cloud (secrets) + GitHub Actions (CI/CD). See `README.md` for the staged migration plan.

**Do not suggest shell scripts as the long-term solution.** The `scripts/` directory is a transitional fallback; equivalent Ansible tasks are the target for new work. When helping with bootstrapping or deployment tasks, orient answers toward Ansible playbooks and roles under `infra/ansible/` even if that directory doesn't exist yet.

## Known Security Issues (Not Yet Resolved)

- `docker/restic/rclone.conf` — contains hardcoded Mega.nz credentials; must be removed from git tracking, credentials rotated, and replaced with an Ansible-templated file
- `docker/arr/torrent.yml` — VPN username and password were hardcoded and are still in git history; they now come from `OPENVPN_USER`/`OPENVPN_PASSWORD` in the arr `.env`, but the credentials must be rotated

Do not suggest committing new secrets to the repo. All secrets belong in Infisical.

## Common Operations

Deploy or update a service stack (current, manual):
```bash
cd docker/<service>
docker compose up -d
```

Bring down a stack:
```bash
docker compose down
```

View logs:
```bash
docker compose logs -f [service-name]
```

Bootstrap a new Debian 13 LXC container (transitional — will be replaced by Ansible):
```bash
bash scripts/lxc_deb_start.sh
```

Create required Docker networks (transitional — will be replaced by Ansible `docker` role):
```bash
bash scripts/docker_networks.sh
```

Create an NFS-backed Docker volume (transitional):
```bash
bash scripts/create_docker_nfs_volume.sh <volume-name> <nfs-device-path>
# NFS server is at 192.168.2.120
```

## Architecture

### Directory Layout

- `docker/` — one subdirectory per service stack, each with its own `docker-compose.yml` (or `.yaml`) and `.env.example`
- `docker/base.yml` — shared base service with common env vars (`PUID=1001`, `PGID=1001`, `TZ=America/Toronto`); stacks extend this via `extends:`
- `scripts/` — transitional shell scripts; being replaced by Ansible roles in `infra/ansible/`
- `infra/tofu/` — OpenTofu config for Proxmox LXC provisioning (added as migration progresses)
- `infra/ansible/` — Ansible roles and playbooks for system config and service deployment (added as migration progresses)

### Docker Networks

Three networks defined in `scripts/docker_networks.sh` must exist before deploying:

| Network | Purpose |
|---|---|
| `arr` | Internal communication between the *arr apps, downloaders and Seerr (by container name) |
| `docker-socket-proxy` | Homepage and TSDProxy read the Docker API (read-only, `POST=0`) |
| `tsdproxy` | Every app with a GUI joins it so TSDProxy can reach its container port |

### TSDProxy (`docker/tsdproxy/`)

- Replaces Traefik. One container watches Docker labels and creates a tailnet machine with HTTPS per labelled app.
- Apps with a GUI join the external `tsdproxy` network and publish **no host ports** (Docker-published ports bypass UFW). TSDProxy reaches them on their container port.
- Opt in with `tsdproxy.enable=true`, `tsdproxy.name=<name>`, `tsdproxy.port.1=443/https:<container port>/http`, and set `homepage.href=https://<name>.fenrir-cardassian.ts.net`.
- qBittorrent shares Gluetun's network namespace, so its TSDProxy labels sit on `gluetun`.
- `config/tsdproxy.yaml` is gitignored (repo-wide `**/config/` rule). On the apps VM Ansible templates it (`apps_host` role): OAuth client if set, else the reusable `TS_AUTHKEY` via `authKeyFile`.
- TSDProxy must start after the apps it proxies. Re-creating an app while its node is logging in leaves it stuck (`state is NoState. Ignoring authkey`) until `docker restart tsdproxy`.

### Storage Conventions

- App config/data: `/mnt/docker/<service>/` on the host (or named Docker volumes for some)
- Media: NFS-mounted paths; paths are injected via `.env` files using variables like `MOVIES_PATH`, `SHOWS_PATH`, etc.
- Backups: Restic backs up `/mnt/docker` daily at 6am to Mega.nz via rclone; restore via `/mnt/backup-restore`

### Adding a New Service

1. Create `docker/<service>/docker-compose.yml`
2. Copy `.env.example` pattern if env vars are needed
3. Add `extends: file: ../base.yml` if the service needs standard `PUID`/`PGID`/`TZ`
4. For tailnet access, join the `tsdproxy` network and add `tsdproxy.*` labels (see TSDProxy above); don't publish host ports
5. For Homepage integration, add `homepage.*` labels (group, name, icon, href)

### Homepage Dashboard (`docker/homepage/`)

Homepage auto-discovers services via Docker labels through the `docker-socket-proxy` network. All services include `homepage.group`, `homepage.name`, `homepage.icon`, and `homepage.href` labels for dashboard integration.

### Key Services

| Stack | Directory | Notes |
|---|---|---|
| Arr suite | `docker/arr/` | Radarr, Radarr 4K, Sonarr, Bazarr, Prowlarr, Profilarr, qBittorrent behind Gluetun, SABnzbd, Seerr, FlareSolverr (off by default: `--profile flaresolverr`) |
| Karakeep | `docker/karakeep/` | Bookmarks; internal `karakeep` network with Chrome + Meilisearch |
| Actual Budget | `docker/actualbudget/` | Budgeting |
| Omnitools | `docker/omnitools/` | Utility tools |
| TSDProxy | `docker/tsdproxy/` | Per-app tailnet hostnames + HTTPS |
| Homepage | `docker/homepage/` | Dashboard |
| Docker Socket Proxy | `docker/docker-socket-proxy/` | Docker API for Homepage |
| Restic | `docker/restic/` | Backup via rclone to Mega.nz |

## Documentation

Project documentation lives in `docs/` — see `docs/index.md` for the full index. Before starting new feature work, scan the index for related prior spikes, decisions, and plans. After completing features or making significant decisions, use the `docs-setup` skill to distill working documents into permanent docs.
