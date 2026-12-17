# Security baseline and known gaps

This page lists what the BaseRift Landing Zone Accelerator secures by default, what it leaves out on purpose, and what it costs to close each gap. Use it to answer a security review, and to agree with a customer on what's in scope.

The accelerator's defaults fit a small company that pays only for what it needs. Some gaps below are deliberate cost trade-offs. Others are work that isn't done yet. The **Status** column says which.

## What's in the baseline

| Area | What the accelerator does | Where |
|---|---|---|
| Governance | Management groups, and 34 ALZ policy assignments. They limit regions, block RDP and SSH from the internet in landing zones, block public PaaS endpoints in `alz-corp`, and audit unused resources. | `30-governance`, [Policies](policies.md) |
| Logging | Activity logs from every subscription, and diagnostic settings for every resource type that policy covers, to one Log Analytics workspace | [ADR 0007](adr/0007-diagnostics-through-policy.md), [ADR 0016](adr/0016-app-service-diagnostics-through-policy.md) |
| VM monitoring | The Azure Monitor Agent and a data collection rule on every VM, through policy | [ADR 0014](adr/0014-vm-monitoring-through-policy.md) |
| Security posture | Microsoft Defender for Cloud foundational CSPM, which is free, and the Microsoft cloud security benchmark | `Deploy-MDFC-Config-H224`, `Deploy-MCSB2-Monitoring` |
| Network | Hub and spoke, no default outbound access in spoke subnets, private DNS zones for private endpoints, and optional egress through Azure Firewall | `20-connectivity`, [ADR 0010](adr/0010-egress-through-hub-firewall.md) |
| Authentication | Microsoft Entra ID sign-in for VMs and the VPN, and shared keys off on the workspace and the state storage | [ADR 0011](adr/0011-point-to-site-vpn-with-entra-id.md) |
| Secure defaults | TLS 1.2 or later, Trusted Launch and encryption at host on VMs, and public access off on PaaS examples | Each layer |
| Supply chain | Exact AVM version pins, provider lock files, and telemetry off unless you opt in | Each layer |
| Pipeline identity | OpenID Connect (OIDC) federation with no secrets, and separate plan and apply identities: Reader for plans, and Owner for applies, in the `prod` environment only | `bootstrap`, and the deployment workflows ([ADR 0027](adr/0027-publish-the-deployment-workflows.md)) |

## Known gaps

| Gap | Risk | Status | To close it | Added cost |
|---|---|---|---|---|
| No role model, break-glass accounts, or Privileged Identity Management (PIM) | Nobody can say who holds Owner at each scope, or how to get in when sign-in fails | Planned | The role model on the [roadmap](roadmap.md) | PIM needs Microsoft Entra ID P2 |
| Microsoft Entra ID sign-in and audit logs aren't exported | Sign-in history stays in Microsoft Entra ID for 7 to 30 days, depending on the license | Planned | A tenant diagnostic setting to the central workspace | Needs Microsoft Entra ID P1 or P2, plus ingestion |
| No alerts or action groups, and `Deploy-SvcHealth-BuiltIn` is dropped | Logs are collected, but nobody is told about an incident or a service health event | Planned | An action group in `10-management`, and service health alerts | Service health alerts are free. Email notifications have a free monthly allowance. |
| No paid Defender plans or endpoint detection and response (EDR) on servers | No threat detection on VMs, SQL, or storage | Cost trade-off | Turn on the plans and add back `Deploy-MDEndpoints` | About USD 4.91 for each server a month, for Defender for Servers Plan 1 in Poland Central |
| Log retention is 30 days | You can't investigate an incident older than 30 days | Cost trade-off | Raise `log_retention_in_days`, or archive to storage | USD 0.13 per GB a month, for retention beyond the included 31 days in Poland Central |
| VPN users reach every spoke on any port, and VPN traffic bypasses the firewall | A compromised account on the VPN can reach RDP on every VM | Documented in [ADR 0011](adr/0011-point-to-site-vpn-with-entra-id.md) | Conditional Access for the VPN app, and NSG rules for `vpn_client_address_pool` | Conditional Access needs Microsoft Entra ID P1 |
| The firewall allows HTTP and HTTPS to any destination | Malware or a person can send data to any website | Documented in [ADR 0010](adr/0010-egress-through-hub-firewall.md) | An FQDN allow-list in `20-connectivity` | None |
| No backup and no disaster recovery region | A deleted or corrupted VM can't be restored | Cost trade-off | Add back `Deploy-VM-Backup`, and plan a second region | A Recovery Services vault, billed per protected instance and storage |
| Nothing logs reads of the Terraform state | The state holds secrets, and you can't see who read it. `Deploy-Diag-LogsCat` doesn't cover blob services. | Planned | A diagnostic setting for blob reads on the state storage account | Log Analytics ingestion, billed per GB |
| No budgets | Spend can grow without warning | Planned | `enable_budget` in `modules/subscription-vending` | None |
| State holds the example VM's generated admin password | Anyone with a data role on the state storage account can read it: both pipeline identities, and the local operators you list in bootstrap | Partial | The state is in Azure Storage, with Microsoft Entra ID sign-in only, versioning, and 30-day soft delete. There's no delete lock yet. Keep `local_operator_object_ids` short. | Storage at a few cents a month |
| No WAF guardrail for internet-facing workloads, and `alz-online` has no assignments | An internet-facing app can go live without a web application firewall. The shared Application Gateway in the hub defaults to Standard_v2, which has none. | Cost trade-off | Set `application_gateway_sku = "WAF_v2"` in `20-connectivity`, and decide where to assign `Audit-AppGW-WAF`. ALZ assigns it at landing zone scope, which doesn't cover the hub. See [ADR 0018](adr/0018-shared-ingress-in-the-hub.md). | About USD 230 a month more for WAF_v2. None for the policy. |
| The shared Application Gateway listens on HTTP only | Traffic between visitors and the gateway isn't encrypted | Planned | An HTTPS listener with a certificate from Key Vault. See the [roadmap](roadmap.md). | Key Vault operations, plus the certificate if you buy one |
| No second reviewer before apply | A change can reach Azure without a second person's review | Partial | CI checks run on each pull request. Plan saves the plans, and Apply applies only those, so you can read them first. On GitHub Team, a required reviewer on an environment needs a public repository. | None |

Check the costs above against the [Azure pricing pages](https://azure.microsoft.com/pricing/) before you turn a feature on. They're starting points for a conversation, not quotes.

## Questions a security review asks

| Question | Answer today |
|---|---|
| Who has Owner or User Access Administrator, and how do they get it? | Not defined yet. The role model on the roadmap answers it. |
| Where are sign-in and audit logs, and how long are they kept? | Activity logs and resource logs: the central workspace, for 30 days. Microsoft Entra ID logs: not exported yet. |
| Who gets alerted, and how? | Nobody yet. Alerts are planned. |
| What protects the servers? | Defender for Cloud foundational CSPM and Trusted Launch. No EDR. |
| How are changes approved? | By the person who runs Deploy all, after they read the plans of a run with `plan_only` ticked. The workflow doesn't enforce that first run. It only stops plans that destroy or replace resources. CI checks run on each pull request. |
| Where's the state, and is it encrypted and backed up? | In the storage account that bootstrap creates: zone-redundant, encrypted at rest, with shared keys off and blob versioning on. Bootstrap's own state stays on the deploying machine. |
| What's the recovery point and recovery time? | Not defined. There's no backup yet. |
