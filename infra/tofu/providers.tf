provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  # TLS is verified (insecure defaults to false). pveproxy serves a Tailscale-issued
  # Let's Encrypt cert, renewed by infra/ansible/playbooks/proxmox.yml, so the
  # endpoint must be the MagicDNS name, not the LAN IP.
}
