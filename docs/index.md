# Docs Index

Quick-reference index of all spikes, decisions, and plans. Scan this before starting new feature work.

## Decisions

_No decisions yet._

## Plans

- [Debian apps VM](plans/apps-vm.md) — Replace bromine with one Debian VM; unified template → tofu module → Ansible flow; TSDProxy; only Karakeep data migrates

## Spikes

### Complete
- [Talos Linux](spikes/talos-linux.md) — K8s node OS: Talos over k3s/Debian, hybrid model with LXC for GPU
- [GitOps — ArgoCD](spikes/gitops-argocd.md) — ArgoCD over FluxCD for learning value and UI feedback loops
- [OpenTofu IaC](spikes/opentofu-iac.md) — OpenTofu stays, scope expands to Talos VMs + cloud providers
- [Secrets — Infisical Cloud + ESO](spikes/secrets-management.md) — Use Infisical Cloud (SaaS), add External Secrets Operator for K8s
- [CNI — Cilium](spikes/cilium-cni.md) — Cilium for eBPF networking, Hubble observability, Gateway API

- [Monitoring](spikes/monitoring.md) — Prometheus + Grafana + Loki + Hubble for full observability
- [Storage](spikes/storage.md) — Longhorn for app data, direct ZFS mount for media, NFS when multi-node

## Templates

- [Spike template](templates/spike.md)
- [Decision template](templates/decision.md)
- [Plan template](templates/plan.md)
