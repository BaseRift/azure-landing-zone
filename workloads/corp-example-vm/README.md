# corp-example-vm workload

This workload deploys one small Windows Server VM into the app subnet of the [`corp-example`](../../landing-zones/corp-example/) landing zone. It has no public IP and no internet access. It's an example of what a workload team deploys into a corp landing zone.

It can also deploy a test web app on Azure App Service, reachable only through a private endpoint in the same subnet. The web app is temporary: it's the back end that the hub's Application Gateway publishes to the internet. See [Test web app](#test-web-app).

It wraps these AVM modules:

- [`Azure/avm-res-resources-resourcegroup`](https://registry.terraform.io/modules/Azure/avm-res-resources-resourcegroup/azurerm/0.5.0) for the resource group.
- [`Azure/avm-res-compute-virtualmachine`](https://registry.terraform.io/modules/Azure/avm-res-compute-virtualmachine/azurerm/0.22.1) for the VM, its network interface, and its disk. It can also create an automatic shutdown schedule, in regions that offer one.
- [`Azure/avm-res-web-serverfarm`](https://registry.terraform.io/modules/Azure/avm-res-web-serverfarm/azurerm/2.1.0) for the App Service plan, behind `enable_web_app`.
- [`Azure/avm-res-web-site`](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1) for the web app and its private endpoint, behind `enable_web_app`.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-corp-example-vm-prod-plc-001` | The workload team's own group, apart from the platform team's network group. |
| Virtual machine | `vm-corp-example-vm-prod-plc-001` | `Standard_D2als_v6`, Windows Server 2025 Datacenter: Azure Edition, in zone 1, with an NVMe disk controller. The computer name is `corpex-vm-001`, because Windows allows 15 characters. |
| Network interface | `nic-corp-example-vm-prod-plc-001` | In the app subnet, with a private IP only. |
| OS disk | `osdisk-corp-example-vm-prod-plc-001` | 32 GiB Standard SSD, from the small-disk image. |
| App Service plan | `asp-corp-example-web-prod-plc-001` | Linux, B1, one worker. Only with `enable_web_app = true`. |
| Web app | `app-corp-example-web-prod-plc-001` | Node.js 24 LTS, with no code, so it serves App Service's default page. Public network access is off. Only with `enable_web_app = true`. |
| Private endpoint | `pep-app-corp-example-web-prod-plc-001` | In the app subnet, with the network interface `nic-pep-app-corp-example-web-prod-plc-001`. Only with `enable_web_app = true`. |

The VM uses these secure defaults:

- **Trusted Launch:** Secure boot and a virtual TPM.
- **Encryption at host:** Encrypts the disk caches on the host too. `landing-zones/corp-example` registers the feature on the subscription.
- **No public IP:** The `Deny-Public-IP-On-NIC` corp policy blocks one anyway.
- **Generated password:** Terraform keeps it in state, and the output is sensitive.
- **Central logs:** The `Deploy-VM-Monitoring` policy installs the Azure Monitor Agent and sends Windows warnings, errors, and Security audit failures to the central workspace. See [Logs](#logs).

## Cost

Prices are pay-as-you-go list prices for Poland Central in USD, from the [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices) in November 2026. The month is 730 hours.

| Item | Monthly cost (USD) |
|---|---|
| `Standard_D2als_v6` VM, Windows license included, running all month | 137.97 |
| E4 Standard SSD OS disk, 32 GiB | 2.40 |
| Managed boot diagnostics | 0. The data is "not currently billed." See [Boot diagnostics](https://learn.microsoft.com/azure/virtual-machines/boot-diagnostics). |
| **Total, running all month** | **140.37** |
| *With `enable_web_app = true`:* B1 Linux App Service plan, at USD 0.01802 an hour | 13.15 |
| *With `enable_web_app = true`:* Private endpoint, at USD 0.01 an hour, plus USD 0.01 for each GB in or out | 7.30 |
| **Total with the web app** | **160.82** |

The VM is billed per hour until you deallocate it. The disk is billed all month. A VM that runs only 10 hours each working day costs about USD 42 for compute. Poland Central has no automatic shutdown, so you deallocate it yourself. See [Stop the machine when you don't need it](#stop-the-machine-when-you-dont-need-it).

### Cheaper sizes need quota

Poland Central offers only the v2 B-series of burstable sizes. It doesn't offer B-series v1 sizes, such as `Standard_B2s` or `Standard_B1ms`, even though the price API lists them. A new subscription can have a quota of 0 for the B-series v2 family, so this layer defaults to `Standard_D2als_v6`, whose family has quota. See [Prerequisites](#prerequisites).

| Size | vCPU / RAM | Monthly cost (USD) | Notes |
|---|---|---|---|
| `Standard_B2ats_v2` | 2 / 1 GiB | 14.60 | Below the 2 GB that Windows Server 2025 needs. See [Hardware requirements](https://learn.microsoft.com/windows-server/get-started/hardware-requirements). |
| `Standard_B2ls_v2` | 2 / 4 GiB | 41.76 | Meets the 4 GB recommended for Desktop Experience. |
| `Standard_B2s_v2` | 2 / 8 GiB | 76.65 | More memory for less money than the default. |
| `Standard_D2als_v6` | 2 / 4 GiB | 137.97 | The default. Full CPU all the time, and only NVMe disk controllers. |

B-series sizes are burstable. They earn CPU credits while idle and spend them under load, so they suit light and test workloads, not sustained CPU use. To switch to one, set `vm_size` and `disk_controller_type = "SCSI"`. The VM was created with NVMe, so read the plan: the switch may not work in place.

### Stop the machine when you don't need it

Azure doesn't offer automatic shutdown schedules (`Microsoft.DevTestLab/schedules`) in Poland Central, so `enable_auto_shutdown` defaults to `false`, and a validation rule blocks it there. Azure bills compute until a VM is *deallocated*. Shutting Windows down from inside the VM only stops it, and you still pay.

Deallocate the VM when you're done, and start it when you need it:

```bash
az vm deallocate -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001
az vm start -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001
```

Check the power state:

```bash
az vm get-instance-view -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001 --query "instanceView.statuses[1].displayStatus" -o tsv
```

`VM deallocated` means compute billing has stopped.

The App Service plan is billed all month, even when the app is idle. Stopping the web app doesn't stop the bill. To stop paying for it, set `enable_web_app = false` and apply. See [App Service pricing](https://azure.microsoft.com/pricing/details/app-service/linux/) and [Azure Private Link pricing](https://azure.microsoft.com/pricing/details/private-link/).

## Key concepts

### Test web app

The web app is a stand-in back end for Application Gateway in [`20-connectivity`](../../platform/20-connectivity/README.md#inbound-web-traffic). It's off by default, because it adds about USD 20 a month. To deploy it, set `enable_web_app = true`. To publish it, add it to `application_gateway_sites` in `20-connectivity`. See [ADR 0018](../../docs/adr/0018-shared-ingress-in-the-hub.md).

- **Private only:** Public network access is off, so the app answers only through its private endpoint. `Deny-Public-Endpoints` on `alz-corp` would reject a public app anyway. Internet visitors reach it through the hub's Application Gateway, which connects to the private endpoint.
- **B1 is the cheapest tier with private endpoints:** Free and Shared plans don't support them. See [Using private endpoints for App Service apps](https://learn.microsoft.com/azure/app-service/overview-private-endpoint).
- **One worker, no zone balancing:** The AVM plan module defaults to three workers with zone balancing, which triples the cost, and B1 doesn't support zone balancing. `main.tf` sets both explicitly.
- **No shared credentials:** FTP is off, and basic authentication is off for FTP and the SCM (Kudu) site. HTTPS is required, with TLS 1.2 or later.
- **Name:** The app's name is also its host name, `app-corp-example-web-prod-plc-001.azurewebsites.net`, so its workload part is `corp-example-web`, not the layer's `corp-example-vm`. Host names are global, so if another Azure customer has the name, the apply fails. Change `instance` if that happens.

#### Logs come from policy

This layer has no diagnostic settings. `Deploy-Diag-LogsCat` doesn't cover App Service apps, so `30-governance` assigns `Deploy-Diag-AppService` at `alz`. It adds the setting `setByPolicy-LogAnalytics` about 10 minutes after Azure creates the app, and sends the `allLogs` category group, such as HTTP, console, and audit logs, to the central workspace. The workspace bills ingestion per GB, so a busy app costs more there too. See [ADR 0016](../../docs/adr/0016-app-service-diagnostics-through-policy.md).

To check that the policy added the setting, run:

```bash
az monitor diagnostic-settings list --resource $(az webapp show -g rg-corp-example-vm-prod-plc-001 -n app-corp-example-web-prod-plc-001 --query id -o tsv) --query "[].name" -o tsv
```

The command returns `setByPolicy-LogAnalytics`.

#### Name resolution comes from policy

Terraform doesn't create a DNS record for the private endpoint. `Deploy-Private-DNS-Zones` on `alz-corp` adds the endpoint to the hub's `privatelink.azurewebsites.net` zone a few minutes after Azure creates it. So `30-governance` must be deployed, or the name doesn't resolve to the private IP. See [Policies](../../docs/policies.md).

`main.tf` sets `private_endpoints_manage_dns_zone_group = false`, so Terraform doesn't fight the policy over the zone group.

#### Check that it works

From the VM, the name resolves to the endpoint's private IP in the app subnet, and the app returns HTTP 200. Run Command needs no network path to the VM:

```bash
az vm run-command invoke -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001 --command-id RunPowerShellScript --scripts "Resolve-DnsName app-corp-example-web-prod-plc-001.azurewebsites.net | Select-Object Name, IPAddress; (Invoke-WebRequest https://app-corp-example-web-prod-plc-001.azurewebsites.net -UseBasicParsing).StatusCode"
```

From the internet, the app returns HTTP 403, because public access is off.

To open the page from your own computer, connect the point-to-site VPN. VPN clients can't resolve the private DNS zones without the DNS Private Resolver, so add the endpoint's private IP to your `hosts` file, the same way as for the VM. See [Connect from your own computer](#connect-from-your-own-computer).

### Internet access, and what it means for Windows

By default, the spoke has no outbound internet access. The VM boots and runs, but Windows can't reach the activation servers or Windows Update. After the activation grace period, Windows shows activation notices, and it gets no security updates. Turn on egress through the hub firewall before this VM runs anything that matters. See [Internet access](../../modules/subscription-vending/README.md#internet-access).

To check egress, connect to the VM, and run these commands in PowerShell:

```powershell
Test-NetConnection azkms.core.windows.net -Port 1688
Invoke-WebRequest https://www.microsoft.com -UseBasicParsing | Select-Object StatusCode
slmgr.vbs /ato
```

### Host name

The landing zone links the spoke to the hub's autoregistration zone, so the VM gets the name `corpex-vm-001.polandcentral.azure.local`. It uses Azure's default DNS, and the spoke is linked to every hub zone, so it can resolve private endpoints. See [Name resolution](../../modules/subscription-vending/README.md#name-resolution).

The VM keeps its old DNS settings until it restarts. If the landing zone switches `spoke_dns_mode` and changes the spoke's DNS servers, restart the VM:

```bash
az vm restart -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001
```

The record disappears while the VM is deallocated, and comes back when it starts.

### How to sign in

The corp policies block public IPs and RDP from the internet. Use one of these options:

- **Point-to-site VPN:** RDP from your own computer with `mstsc`, through the hub's VPN gateway. See [Connect from your own computer](#connect-from-your-own-computer).
- **Azure Bastion:** RDP in the browser, through the hub's Bastion and the peering. Bastion is off by default, because it adds significant monthly cost. To turn it on, set `enable_bastion = true` in `20-connectivity`. See [Sign in with Microsoft Entra ID](#sign-in-with-microsoft-entra-id) and [Connect through Azure Bastion with the local password](#connect-through-azure-bastion-with-the-local-password).
- **Run Command:** Runs a PowerShell script in the VM through the Azure control plane. It's free and needs no network path. See [Run Command](https://learn.microsoft.com/azure/virtual-machines/windows/run-command).
- **Serial console:** A text console through boot diagnostics, which this layer turns on. See [Serial console for Windows](https://learn.microsoft.com/troubleshoot/azure/virtual-machines/windows/serial-console-windows).

### Sign in with Microsoft Entra ID

The VM joins Microsoft Entra ID through the `AADLoginForWindows` extension. You sign in with your Microsoft Entra account instead of the shared local password. Azure RBAC decides who can sign in, and Conditional Access and MFA apply. See [Sign in to a Windows VM by using Microsoft Entra ID](https://learn.microsoft.com/entra/identity/devices/howto-vm-sign-in-azure-ad-windows).

- **Who can sign in:** The principals in `vm_admin_login_principals` get the **Virtual Machine Administrator Login** role on the resource group. Owner or Contributor alone doesn't grant sign-in.
- **Use a cloud-only member account.** Guest (B2B) accounts can't sign in. Neither can a member account that a personal Microsoft account backs, such as the account you get when you sign up for Azure with a personal email: its name contains `#EXT#`, and its identity issuer is `MicrosoftAccount`. Create a member account in the tenant, such as `name@<tenant>.onmicrosoft.com`, for VM sign-in.
- **Bastion signs in as the portal user.** In the portal flow, Bastion uses the account that's signed in to the Azure portal, not one that you type. Sign in to the portal as the member account, for example, in an InPrivate window.
- **Reader on the hub side:** Through Bastion, the user also needs Reader on the Bastion host and on the VM's virtual network, because Bastion is in a peered network. This layer doesn't grant those roles. See [Microsoft Entra ID authentication for Bastion](https://learn.microsoft.com/azure/bastion/bastion-entra-id-authentication).
- **To change a principal, add a new key.** The role assignment's name comes from the map key. azapi would update `principalId` in place, and Azure rejects that change.
- **Bastion SKU:** Basic supports Entra sign-in from the portal, in preview. The native RDP client (`az network bastion rdp --enable-mfa`) needs Standard or Premium.
- **Network:** The VM needs outbound HTTPS to `login.microsoftonline.com`, `enterpriseregistration.windows.net`, and `pas.windows.net`. The hub firewall's web rule allows it.

To connect through Bastion in the portal, set **Authentication type** to **Microsoft Entra ID**.

> [!WARNING]
> **Known issue:** In tests in Poland Central, in November 2026, the portal flow didn't work with Bastion Basic or Standard. The session ends with `An internal error has occurred within the Bastion Host`. The VM is Microsoft Entra joined, RBAC is in place, and the VM never receives a sign-in attempt. The Microsoft Entra sign-in log shows `The target-device identifier in the request {targetDeviceId} was not found in the tenant {tenantId}`. The cause isn't confirmed. One lead is that the Azure VM name differs from the Windows computer name. Until it's solved, use the local administrator.

### Connect through Azure Bastion with the local password

The local administrator stays as a break-glass account, for when Microsoft Entra ID sign-in fails. You sign in as `localadmin`, with the password that Terraform generated. Copy it straight to the clipboard, so it never shows on screen:

1. In a PowerShell window, go to this folder, and copy the password:

   ```powershell
   cd workloads/corp-example-vm
   terraform output -raw admin_password | Set-Clipboard
   ```

2. In the Azure portal, open `vm-corp-example-vm-prod-plc-001`, select **Connect**, and then select **Bastion**.
3. Set **Authentication type** to **VM Password**, enter `localadmin` as the username, and paste the password.
4. Select **Connect**. The session opens in a new browser tab.
5. Clear the clipboard:

   ```powershell
   Set-Clipboard -Value $null
   ```

The default Bastion SKU, Basic, supports connections from the portal only. The native RDP client needs Standard or Premium, so set `bastion_sku` in `20-connectivity`. Changing the SKU re-creates Bastion. See [Bastion SKUs](https://learn.microsoft.com/azure/bastion/configuration-settings#skus).

### Connect from your own computer

The VPN gives your computer a route to the spoke, so you can use `mstsc` with the VM's private IP, `10.0.4.4`. Before you start, set these up:

- In `20-connectivity`, set `enable_vpn_gateway` and `enable_vpn_point_to_site` to `true`. See [Point-to-site access](../../platform/20-connectivity/README.md#point-to-site-access).
- In `landing-zones/corp-example`, set `use_hub_gateway = true` and `vpn_client_address_pool`.
- Connect with the Azure VPN Client. Check that `Get-NetRoute -DestinationPrefix 10.0.4.0/24` shows the VPN adapter.

When you connect, `mstsc` asks for your credentials in a pop-up on your own computer. That's Network Level Authentication: the VM requires it, so the pop-up appears before the remote session opens. If you see it, the network path works.

**With the local administrator:**

1. Copy the password with `terraform output -raw admin_password | Set-Clipboard`.
2. Open `mstsc`, and connect to `10.0.4.4`. On the **Advanced** tab, make sure that **Use a web account to sign in to the remote computer** is cleared.
3. In the pop-up, select **More choices** > **Use a different account**.
4. Enter `corpex-vm-001\localadmin`, and paste the password. The prefix is the VM's Windows computer name. Without it, Windows can look for `localadmin` on your own computer.

**With Microsoft Entra ID:**

1. Your computer must resolve the VM's full name, `corpex-vm-001.polandcentral.azure.local`. The web account option rejects IP addresses, and the name must match the device in Microsoft Entra ID. VPN clients can't resolve the private DNS zones without the DNS Private Resolver, so add a line to `C:\Windows\System32\drivers\etc\hosts` as administrator:

   ```
   10.0.4.4    corpex-vm-001.polandcentral.azure.local
   ```

2. Open `mstsc`. On the **Advanced** tab, select **Use a web account to sign in to the remote computer**.
3. Connect to `corpex-vm-001.polandcentral.azure.local`, and sign in with your Microsoft Entra account, in the `user@domain.com` format.

Without the web account option, `mstsc` sends a Microsoft Entra account through NTLM, and the VM rejects it as an unknown user.

**If sign-in fails**, the VM's Security log shows why, as event ID 4625. The agent sends audit failures to the central workspace, so you can query them there:

```kusto
Event
| where Computer startswith "corpex-vm-001" and EventLog == "Security" and EventID == 4625
| project TimeGenerated, RenderedDescription
| take 5
```

The events reach the workspace a few minutes after they happen. To read them right away, use Run Command, which needs no network path:

```bash
az vm run-command invoke -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001 --command-id RunPowerShellScript --scripts "Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 5 | Format-List TimeCreated, Message"
```

| Sub-status | Meaning |
|---|---|
| `0xc0000064` | The user doesn't exist on the VM. Check the prefix, or use the web account option for Microsoft Entra accounts. |
| `0xc000006a` | Wrong password. Check whether someone changed it. See [The admin password](#the-admin-password). |

### Logs

This layer has no monitoring code. The `Deploy-VM-Monitoring` policy in `30-governance` attaches the `id-ama-prod-plc-001` identity, installs the Azure Monitor Agent, and links the `dcr-vm-prod-plc-001` data collection rule from `10-management`. See [ADR 0014](../../docs/adr/0014-vm-monitoring-through-policy.md).

`main.tf` still lists the identity in `managed_identities`. The policy adds it to the VM, and if Terraform didn't know about it, the next apply would remove it. Then the policy would add it back, on every remediation.

The policy acts a few minutes after Azure creates the VM. Check that the agent reports in:

```kusto
Heartbeat
| where Computer startswith "corpex-vm-001"
| summarize LastSeen = max(TimeGenerated) by Computer
```

If nothing arrives after 15 minutes, check for the `AzureMonitorWindowsAgent` extension on the VM, and the policy's compliance state in the Azure portal under **Policy** > **Compliance**.

### The admin password

The module generates the password and keeps it in the Terraform state, in plain text. `sensitive = true` only hides it in `plan` and `apply` output. `terraform output -raw admin_password` still shows it. While state is local, protect `terraform.tfstate` like a password file.

Terraform doesn't notice when someone changes the password inside the VM, so `terraform output` keeps showing the old one. To check, compare the account's `PasswordLastSet` with the date the VM was created. Run `Get-LocalUser localadmin | Select-Object PasswordLastSet` through Run Command.

To reset the password without reading it, run:

```bash
az vm user update -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001 -u localadmin -p "<new-password>"
```

## Prerequisites

- Terraform 1.10 or later.
- `landing-zones/corp-example` deployed. This layer looks up the app subnet by name, so `terraform plan` fails until the subnet exists.
- `10-management` deployed. This layer looks up the Azure Monitor Agent identity by name, in the subscription that `management_subscription_id` names.
- Contributor on the workload subscription.
- For the test web app: `30-governance` deployed, so that the policies create the private endpoint's DNS record and the app's diagnostic setting. See [DNS comes from policy](#name-resolution-comes-from-policy).
- vCPU quota for the VM's family in the region. A new subscription can start with 0 for some families. Check it:

  ```bash
  az vm list-usage -l polandcentral --subscription <subscription-id> --query "[?contains(name.value, 'Dalv6') || contains(name.value, 'Bsv2')]" -o table
  ```

  If the portal can't raise a quota on its own, it asks you to open a support request. Select the issue type **Service and subscription limits (quotas)**. Quota requests are free on every support plan.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd workloads/corp-example-vm
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

4. Check that the VM runs:

   ```bash
   az vm run-command invoke -g rg-corp-example-vm-prod-plc-001 -n vm-corp-example-vm-prod-plc-001 --command-id RunPowerShellScript --scripts "hostname"
   ```

   The command returns `corpex-vm-001`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| azapi | ~> 2.12 |
| azurerm | ~> 4.36 |
| random | >= 3.6.2, < 4.0.0 |
| time | ~> 0.13 |
| tls | ~> 4.0 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | 2.14.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| app\_service\_plan | Azure/avm-res-web-serverfarm/azurerm | 2.1.0 |
| naming | ../../modules/naming | n/a |
| resource\_group | Azure/avm-res-resources-resourcegroup/azurerm | 0.5.0 |
| virtual\_machine | Azure/avm-res-compute-virtualmachine/azurerm | 0.22.1 |
| web\_app | Azure/avm-res-web-site/azurerm | 0.25.1 |

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource.ama_identity](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.app_subnet](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| management\_subscription\_id | ID of the management subscription. 10-management must have created the Azure Monitor Agent identity in it. The VM attaches that identity, so Terraform agrees with the VM monitoring policy. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| workload\_subscription\_id | ID of the workload subscription. landing-zones/corp-example must have created the spoke network in it. | `string` | n/a | yes |
| admin\_username | Name of the local administrator account. Azure rejects common names such as admin and administrator. | `string` | `"localadmin"` | no |
| auto\_shutdown\_time | Daily shutdown time, in 24-hour hhmm format, for example, 1900. | `string` | `"1900"` | no |
| auto\_shutdown\_timezone | Windows time zone ID for auto\_shutdown\_time, for example, Central European Standard Time. | `string` | `"Central European Standard Time"` | no |
| computer\_name | Windows computer name. Windows allows at most 15 characters. | `string` | `"corpex-vm-001"` | no |
| disk\_controller\_type | Disk controller for the VM: NVMe or SCSI. It must match vm\_size. v6 sizes such as Standard\_D2als\_v6 support only NVMe, and B-series v2 sizes support only SCSI. | `string` | `"NVMe"` | no |
| enable\_auto\_shutdown | Shut down the VM every day at auto\_shutdown\_time, to cut compute cost. Azure doesn't offer the Microsoft.DevTestLab/schedules resource in every region, including Poland Central, so it's off by default. See README.md. | `bool` | `false` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_web\_app | Deploy a test web app: a Linux App Service plan, a web app with public access off, and a private endpoint in the spoke's app subnet. Application Gateway in 20-connectivity can publish it to the internet. Costs about USD 20 a month at B1. See README.md. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| landing\_zone | The workload value of the landing zone that holds the spoke network. This layer builds the spoke's names from it. | `string` | `"corp-example"` | no |
| location | Azure region for the VM. Use the spoke network's region. | `string` | `"polandcentral"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| vm\_admin\_login\_principals | Microsoft Entra users or groups that sign in to the VM as administrators, keyed by a short name. Each gets the Virtual Machine Administrator Login role on the resource group. Use member accounts or groups of the VM's tenant: guest (B2B) accounts can't sign in. Prefer groups over individual users. To change a principal, add a new key. | ```map(object({ principal_id = string principal_type = optional(string, "Group") }))``` | `{}` | no |
| vm\_size | VM size. Standard\_D2als\_v6 has 2 vCPUs and 4 GiB, with no CPU credits. Standard\_B2s\_v2 costs less, but a new subscription can have no quota for it. See README.md. | `string` | `"Standard_D2als_v6"` | no |
| web\_app\_sku\_name | SKU of the web app's App Service plan. B1 is the cheapest tier that supports private endpoints. Free and Shared don't. | `string` | `"B1"` | no |
| workload | Workload component of this layer's resource names. | `string` | `"corp-example-vm"` | no |
| zone | Availability zone for the VM: 1, 2, or 3. The VM and its disk stay in this zone. | `string` | `"1"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| admin\_password | Generated password of the local administrator. Copy it with terraform output -raw admin\_password \| Set-Clipboard, so it doesn't show on screen. See README.md. |
| admin\_username | Name of the local administrator account. |
| private\_ip\_address | Private IP address of the VM in the spoke's app subnet. |
| resource\_group\_name | Name of the resource group that holds the VM. |
| vm\_id | Resource ID of the VM. |
| vm\_name | Name of the VM resource in Azure. |
| web\_app\_host\_name | Default host name of the test web app. It resolves to the private endpoint's IP address from the hub and the spokes. Null when enable\_web\_app is false. |
| web\_app\_name | Name of the test web app, or null when enable\_web\_app is false. |
<!-- END_TF_DOCS -->
