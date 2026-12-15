# 20-connectivity

This root deploys the connectivity layer of the demo: the hub network, the private DNS zones, and the optional firewall, Bastion, gateways, DNS resolver, and Application Gateway. Deploy it second, after `10-management` and before `30-governance`.

The resources, their cost, and their design are in [`modules/connectivity`](../../../../modules/connectivity/README.md). Read its cost section before you turn on a feature flag. This root adds only what a module can't hold: `providers.tf` pins `azurerm` and `azapi` to your tenant and the connectivity subscription, whatever the Azure CLI has selected.

## Prerequisites

- Terraform 1.11 or later.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Contributor on the connectivity subscription.
- No earlier layer. This layer doesn't read anything from `10-management`.

## Usage

1. Copy the example variables file, and fill in your values. The tenant and subscription IDs go in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/platform/20-connectivity
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init "-backend-config=../../backend.hcl"
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../../shared.tfvars" -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

4. Deploy `30-governance`, and run its remediation script, as its README describes. Then [check the diagnostic settings](#check-the-diagnostic-settings).

## Check the diagnostic settings

The `Deploy-Diag-LogsCat` policy adds a diagnostic setting to each hub resource. Terraform doesn't manage these settings, so a plan doesn't show them. Check that the policy added one to the hub:

```bash
az monitor diagnostic-settings list --resource "$(terraform output -raw hub_virtual_network_id)" --query "[].name" -o tsv
```

The command returns `setByPolicy-LogAnalytics`. If it returns nothing, check the hub's compliance with `Deploy-Diag-LogsCat` under **Policy** > **Compliance** in the Azure portal.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.11 |
| azapi | ~> 2.12 |
| azurerm | ~> 4.36 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| connectivity | ../../../../modules/connectivity | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription that holds the hub network and the private DNS zones. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant, and VPN users sign in to it. | `string` | n/a | yes |
| address\_space | IP range for the hub and all spoke networks in this region. | `string` | `"10.0.0.0/16"` | no |
| application\_gateway\_max\_capacity | Most instances that Application Gateway scales out to. | `number` | `2` | no |
| application\_gateway\_sites | Web apps that Application Gateway publishes, keyed by a short site name. See modules/connectivity for the fields. | ```map(object({ backend_fqdn = string host_names = optional(list(string), []) probe_path = optional(string, "/") }))``` | `{}` | no |
| application\_gateway\_sku | Application Gateway SKU: Standard\_v2 or WAF\_v2. | `string` | `"Standard_v2"` | no |
| bastion\_sku | Azure Bastion SKU: Basic, Standard, or Premium. | `string` | `"Basic"` | no |
| enable\_application\_gateway | Create Application Gateway v2 to publish application\_gateway\_sites. Adds significant monthly cost. | `bool` | `false` | no |
| enable\_bastion | Create Azure Bastion. Adds significant monthly cost. | `bool` | `false` | no |
| enable\_ddos\_protection | Create an Azure DDoS Network Protection plan. Costs about USD 3,000 a month. | `bool` | `false` | no |
| enable\_expressroute\_gateway | Create an ExpressRoute gateway. Adds significant monthly cost. | `bool` | `false` | no |
| enable\_firewall | Create Azure Firewall and its egress rules. Adds significant monthly cost. | `bool` | `false` | no |
| enable\_private\_dns\_resolver | Create Azure DNS Private Resolver. Costs USD 180 a month. | `bool` | `false` | no |
| enable\_private\_dns\_zones | Create the Azure Private Link private DNS zones, linked to the hub. On by default, because 30-governance and private endpoints need them. Costs about USD 19 a month. | `bool` | `true` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. | `bool` | `false` | no |
| enable\_vpn\_gateway | Create a VPN gateway. Adds significant monthly cost. | `bool` | `false` | no |
| enable\_vpn\_point\_to\_site | Let users connect with the Azure VPN Client and Microsoft Entra ID sign-in. Needs enable\_vpn\_gateway. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| firewall\_sku\_tier | Azure Firewall SKU tier: Basic, Standard, or Premium. | `string` | `"Basic"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the hub network. | `string` | `"polandcentral"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| vpn\_client\_address\_pool | IP range for point-to-site VPN clients. | `string` | `"172.16.200.0/24"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| application\_gateway\_public\_ip\_address | Public IP address of Application Gateway. Point your domain's DNS A record at it. Null when enable\_application\_gateway is false. |
| dns\_resolver\_inbound\_ip\_addresses | IP addresses of the DNS Private Resolver inbound endpoints. |
| dns\_resource\_group\_name | Name of the resource group that holds the private DNS zones. |
| firewall\_private\_ip\_address | Private IP address of Azure Firewall. Null when enable\_firewall is false. |
| hub\_virtual\_network\_id | Resource ID of the hub virtual network. |
| hub\_virtual\_network\_name | Name of the hub virtual network. |
| private\_dns\_zone\_resource\_ids | Resource IDs of the Private Link private DNS zones. |
| resource\_group\_name | Name of the hub resource group. |
| vpn\_client\_address\_pool | IP range of point-to-site VPN clients. Null when enable\_vpn\_point\_to\_site is false. |
<!-- END_TF_DOCS -->
