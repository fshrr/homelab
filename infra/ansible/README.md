# Ansible

System configuration for VMs and LXCs. Complements `infra/tofu/` (which creates the VMs). Supersedes `scripts/vm_deb_start.sh` and `scripts/lxc_deb_start.sh`.

## Setup

```bash
uv tool install ansible-core ansible-lint   # or: brew install ansible
cd infra/ansible
ansible-galaxy collection install -r requirements.yml
```

## Roles

| Role | What it does |
|---|---|
| `base` | System essentials (build tools, curl, git, nfs-common, chrony, cloud-init), purge distro docker, sysctl tuning, timezone; qemu-guest-agent on KVM guests only. Safe for LXC and headless hosts |
| `hardening` | Kernel hardening sysctls (`99-hardening.conf`), fail2ban, unattended-upgrades |
| `ssh` | `sshd_config.d/99-hardening.conf`, validated before restart; `ssh.socket` override and fail2ban port pin when `ssh_port` is not 22 |
| `firewall` | UFW: allow in on `tailscale0`, 41641/udp, SSH from `lan_cidr`; deny everything else inbound |
| `tailscale` | deb822 repo, unattended join with an auth key passed via `file:`, `--ssh`, operator, fails on tag drift |
| `docker` | docker-ce + compose plugin, docker group, pinned lazydocker |
| `node` | NodeSource Node 24 + npm, pinned pnpm, `.npmrc` allow-scripts so node-pty builds under npm 11 |
| `terminal` | zsh, tmux, pinned oh-my-posh and zinit, zsh as login shell |
| `cli` | neovim, fzf, zoxide, eza, fd, ripgrep, lazygit, git-delta, pinned yazi; previewers behind `cli_yazi_previews` |
| `dotfiles` | stow + clone `fshrr/dotfiles`, `install.sh <profile>`; `dotfiles_profile: skip` to disable |
| `dev_tools` | gh, Claude Code, pinned uv and ast-grep |
| `pve_tailscale_cert` | Proxmox hosts only: Tailscale-issued Let's Encrypt cert for pveproxy (`:8006`), staged outside pmxcfs, daily systemd timer renews it and reloads pveproxy |
| `apps_host` | Apps VM: formats/mounts the NVMe data disks by SCSI slot, virtiofs media mount, appdata and library dirs (UID 1001; Seerr 1000), Docker networks, syncs the repo's `docker/` to `/opt/homelab/docker`, templates the arr `.env` and TSDProxy config, `docker compose up` for each stack |
| `t3code` | pinned `npm -g t3`, system unit with `User=` ordered after tailscaled, `--tailscale-serve`, HTTPS probe |

Every role has `defaults/main.yml` with role-prefixed vars. Group vars in `inventory/group_vars/all.yml` feed them via `admin_user`, `timezone`, `lan_cidr`, `ssh_port`, `tailscale_*`, `dotfiles_profile`.

## Playbooks

### `playbooks/t3code.yml` — T3 Code server

Fresh Ubuntu 26.04 cloud-init clone → hardened dev VM running [T3 Code](https://www.npmjs.com/package/t3) headless over Tailscale.

Prereqs:
- VM cloned from the Proxmox cloud template with `cpu: host`, root disk resized, SSH key access for `admin_user`, passwordless sudo.
- Tailscale OAuth client with `auth_keys` scope for `tag:servers`, stored in Infisical at `/tailscale` as `TS_AUTHKEY` with value `tskey-client-...?ephemeral=false&preauthorized=true`. OAuth client secrets do not expire; plain auth keys do.
- Tailnet ACL has an `ssh` section covering `tag:servers` (for `tailscale_ssh: true`).
- Host listed under `t3code` in `inventory/hosts.yml`, `ansible_host` set to its MagicDNS name once joined (LAN IP for the very first run).

Run:

```bash
infisical run --path=/tailscale -- ansible-playbook playbooks/t3code.yml
```

Idempotent; second run reports `changed=0`.

### `playbooks/claude-code.yml` — Claude Code workstation

Same baseline as t3code without the `t3code` role: a hardened Ubuntu VM you SSH into over Tailscale to run Claude Code. VM 113 is created by `infra/tofu/claude-code.tf`. Prereqs are the same as t3code (Tailscale OAuth key in Infisical at `/tailscale`, ACL `ssh` section for `tag:servers`).

First run, before the VM is on the tailnet, point Ansible at its DHCP address:

```bash
infisical run --path=/tailscale -- ansible-playbook playbooks/claude-code.yml -e ansible_host=192.168.2.X
```

Afterwards the MagicDNS name in `inventory/hosts.yml` works and the flag can be dropped. Then `claude auth login` and `gh auth login` on the box.

If `/tailscale` does not exist yet in Infisical, everything except the tailnet join can be applied first and the role re-run later:

```bash
ansible-playbook playbooks/claude-code.yml -e ansible_host=192.168.2.X --skip-tags tailscale
```

The `infisical run` commands here read the project id from `.infisical.json` in this directory.

### `playbooks/baseline.yml` + `playbooks/apps.yml` — Debian apps VM

`baseline.yml` holds the roles every VM gets (base, hardening, ssh, firewall, tailscale); purpose playbooks import it with `baseline_hosts`. `apps.yml` adds `docker` + `apps_host` for VM 115.

```bash
infisical run --path=/tailscale -- ansible-playbook playbooks/apps.yml
# first run only: -e ansible_host=<IP from `tofu output apps`>
```

Secrets read from the environment: `TS_AUTHKEY` (tailnet join), `TS_OAUTH_CLIENT_ID`/`TS_OAUTH_CLIENT_SECRET` (TSDProxy, preferred; without them TSDProxy uses `TS_AUTHKEY`, which must be reusable and tagged), `OPENVPN_USER`/`OPENVPN_PASSWORD` (turns on the `torrent` profile when set). Idempotent; second run reports `changed=0`.

### `playbooks/proxmox.yml` — Proxmox nodes

Host-only roles; the VM baseline is deliberately not applied (PVE owns its network, firewall and packages). Runs as root over SSH, no `become`. Requires MagicDNS + HTTPS certificates enabled for the tailnet.

```bash
ansible-playbook playbooks/proxmox.yml
```

## Updating pinned tools

Versions and sha256 live in each role's `defaults/main.yml` (`terminal_*`, `cli_yazi_*`, `dev_tools_*`, `docker_lazydocker_*`, `node_pnpm_version`, `t3code_version`). Bump both lines, commit, re-run. Hashes come from each project's release checksum asset:

```bash
curl -sL https://github.com/JanDeDobbeleer/oh-my-posh/releases/download/v<ver>/checksums.txt | grep posh-linux-amd64
curl -sL https://github.com/astral-sh/uv/releases/download/<ver>/uv-x86_64-unknown-linux-gnu.tar.gz.sha256
curl -sL https://github.com/jesseduffield/lazydocker/releases/download/v<ver>/checksums.txt | grep Linux_x86_64
curl -sLo yazi.deb https://github.com/sxyazi/yazi/releases/download/v<ver>/yazi-x86_64-unknown-linux-gnu.deb && shasum -a 256 yazi.deb
curl -sLo ag.zip https://github.com/ast-grep/ast-grep/releases/download/<ver>/app-x86_64-unknown-linux-gnu.zip && shasum -a 256 ag.zip
```

pnpm is pinned by npm version only; the registry checks package integrity.

Claude Code is unpinned on purpose (self-updating).

## Manual steps

`claude auth login`, `gh auth login`, `t3 pair --tailscale`.

Service management on the VM:

```bash
systemctl status t3code
journalctl -u t3code -f
```
