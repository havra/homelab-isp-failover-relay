# Homelab ISP failover relay

Inbound failover relay for a home LAN. When the primary ISP is down and the
cellular backup has no public IP, an Azure VM with a static public IP receives
traffic and forwards it over WireGuard to the LAN. The home router dials out
(the router is the initiator, the VM is the listener).

This is a **sanitized example** of the relay used in Ricardo Havranek's lab.
Real subscription IDs, public IPs, home WAN addresses, SSH keys, and
WireGuard keys are not in this repository. Placeholder addresses use
`203.0.113.0/24` and `198.51.100.0/24` (documentation ranges) and `10.0.0.0/24`
for the LAN.

## Built with Grok / Grok Bot

Grok Bot helped turn the live failover VM into Terraform and Bicep, documented
the nftables forward table, and set up plan-only CI so apply still requires
the owner's approval. Use this as a starting point, not as a drop-in of a
live deployment.

Inbound failover relay for the home LAN. When the primary ISP is down, the cellular
backup has no public IP. This Azure VM (public static IP) receives traffic and forwards it over
WireGuard to the LAN. The **UniFi router dials out** to the VM (UniFi = initiator, VM = listener).

```
Internet -> 203.0.113.10 (Azure NSG) -> nftables DNAT on eth0 -> wg0 (10.200.0.1)
         -> UniFi (10.200.0.2) -> 10.0.0.0/24
```

## Live deployment (2026-10-16)
| Item | Value |
|---|---|
| RG / region | example-failover-rg / westus2 |
| VM | example-failover-vm, Standard_B1s, Ubuntu 24.04, admin `you` |
| Public IP | 203.0.113.10 (Standard, static) |
| VNet | example-failover-vnet 10.30.0.0/16, subnet default 10.30.0.0/24 |
| NSG | SSH 22 from 198.51.100.10/32 + 10.200.0.0/24; UDP 51820 any; TCP 80/443/2222 any |

### Forwards (nftables `table ip relay`, /etc/nftables.conf)
The live table is `table ip relay` (IPv4 family, loaded by nftables.service from /etc/nftables.conf).
Port 2222 goes to a reverse proxy on 10.0.0.10:2222 (TCP router) rather than straight to the SSH bastion, because the home router
drops tunnel traffic to port 22 on that host (the old file is backed up on the VM as /etc/nftables.conf.bak).
| Public | LAN target |
|---|---|
| TCP 443 | 10.0.0.10:443 (Traefik) |
| TCP 80 | 10.0.0.10:80 |
| TCP 2222 | 10.0.0.10:2222 (Traefik TCP router -> SSH bastion) |

Forwarded traffic is masqueraded into wg0, so **backends see 10.200.0.1 as the source**, not the real client.
SSH 22 to the VM itself is not open to the internet. During failover the home WAN IP changes, so
SSH the VM over the tunnel (10.200.0.1).

## WireGuard
- VM wg0: 10.200.0.1/24, listen 51820/udp, peer UniFi 10.200.0.2/32 with AllowedIPs 10.200.0.2/32, 10.0.0.0/24.
- Both keypairs are generated **on the VM** (`/etc/wireguard/*.key`, mode 600). No keys are in this repo.
- UniFi client config: `/home/you/unifi-wg-client.conf` (mode 600). It contains the UniFi private key, so copy it
  over SSH only, then upload it in UniFi -> VPN -> VPN Client -> WireGuard -> upload .conf.
- UniFi notes: the client's AllowedIPs is 10.200.0.1/32 only (don't route the internet via Azure). Make sure the
  UniFi firewall/route allows 10.200.0.1 -> 10.0.0.0/24. Ideally pin the VPN client to the cellular WAN or both WANs.
- Test after handshake: `sudo wg show`, `curl -k https://203.0.113.10`, `nc -vz 203.0.113.10 2222`.

## IaC
- `terraform/`: azurerm v4. `imports.tf` adopts every live resource (import blocks), so the first plan should
  show imports plus in-place changes only. `custom_data`/`admin_ssh_key` are in `ignore_changes`: the live VM was built
  without cloud-init, and changing either would force a replacement.
- `bicep/`: the same resources. `includeCloudInit=false` by default, because customData cannot be changed on an existing VM.
- `cloud-init/relay.yaml`: WireGuard, nftables and sysctl for a fresh rebuild. Keys are generated at first boot.
- Copy `terraform/terraform.tfvars.example` to `terraform.tfvars` (gitignored). Only the **public** SSH key goes there.

## Pipelines
| Pipeline | File | Triggers | Runs today |
|---|---|---|---|
| example-failover-terraform | pipelines/terraform.yml | PR + push to main on terraform/**, cloud-init/** | fmt + validate only |
| example-failover-bicep | pipelines/bicep.yml | PR + push to main on bicep/**, cloud-init/** | bicep build only |

Plan/what-if stages run only when `enableAzure=true`. Apply/deploy stages run only on main when
`enableApply`/`enableDeploy=true`, and they go through the **`example-failover-prod`** environment (approval check: repo owner).

### State of the enablement
- **Remote state (created 2026-10-16):** RG `example-tfstate-rg` (westus2), storage `exampletfstate` (StorageV2 Standard_LRS,
  HTTPS only, TLS1.2, public blob access off, versioning on, blob and container soft delete 14 days), container `tfstate`.
  The backend uses Azure AD auth (`use_azuread_auth`), so no storage keys are used.
- **Bicep has no state file.** ARM's deployment history is the record, and what-if compares against live resources.
- **Service connection `example-failover-sc`:** workload identity federation, app registration `example-failover-sc`
  (appId <APP_REGISTRATION_ID>), no client secret. Roles: Reader on the subscription,
  Contributor on `example-failover-rg`, Storage Blob Data Contributor on the `tfstate` container.
- **Pipeline variables:** `SUBSCRIPTION_ID`, `ADMIN_SSH_PUBLIC_KEY` (public key).
- `enableAzure`, `enableApply` and `enableDeploy` are still `false`. Flip `enableAzure` to get plans and what-if. Apply and deploy
  additionally need `enableApply`/`enableDeploy` plus the `example-failover-prod` approval (repo owner).
