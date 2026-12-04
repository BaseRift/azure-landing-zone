module "naming" {
  source = "../../../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

# The hub module doesn't create resource groups. The DNS zones get their own
# group, as in the ALZ accelerator, so the Deploy-Private-DNS-Zones policy has
# one clear place to point at.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.5.0"
  for_each = {
    hub = local.resource_group_name
    dns = local.dns_resource_group_name
  }

  name             = each.value
  location         = var.location
  tags             = local.tags
  enable_telemetry = var.enable_telemetry
}

# No diagnostic settings here: the Deploy-Diag-LogsCat policy from 30-governance
# adds them, and sends the logs to the central workspace. See docs/adr/0007.
module "hub" {
  source  = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm"
  version = "0.18.4"

  location         = var.location
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  default_naming_convention = local.hub_naming_convention
  default_naming_convention_sequence = {
    starting_number = tonumber(var.instance)
    # Same width as var.instance, which modules/naming checks.
    padding_format = "%0${length(var.instance)}d"
  }

  # The module creates a DDoS plan unless you turn it off.
  hub_and_spoke_networks_settings = {
    enabled_resources = {
      ddos_protection_plan = var.enable_ddos_protection
    }
  }

  hub_virtual_networks = {
    (local.hub_key) = {
      location                  = var.location
      is_primary                = true
      default_parent_id         = module.resource_group["hub"].resource_id
      default_hub_address_space = var.address_space

      # The Application Gateway subnet skips the module's route table, which
      # sends 0.0.0.0/0 to the firewall: v2 doesn't support forced tunneling.
      # https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure#supported-user-defined-routes
      hub_virtual_network = {
        subnets = {
          for key, subnet in {
            (local.application_gateway_hub_subnet_key) = {
              name             = local.application_gateway_subnet_name
              address_prefixes = [local.application_gateway_subnet_prefix]
              network_security_group = {
                id = try(module.application_gateway_nsg[0].resource_id, null)
              }
              route_table = {
                assign_generated_route_table = false
              }
            }
          } : key => subnet if var.enable_application_gateway
        }
      }

      # Most of these default to true in the module, so set every flag here.
      enabled_resources = {
        firewall                              = var.enable_firewall
        firewall_policy                       = var.enable_firewall
        bastion                               = var.enable_bastion
        virtual_network_gateway_vpn           = var.enable_vpn_gateway
        virtual_network_gateway_express_route = var.enable_expressroute_gateway
        private_dns_zones                     = var.enable_private_dns_zones
        private_dns_resolver                  = var.enable_private_dns_resolver
        # DNS security policy and NAT gateway: add flags when a customer needs them.
        dns_resolver_policy = false
        nat_gateway         = false
      }

      firewall = {
        sku_tier = var.firewall_sku_tier
        # Basic needs a management IP. Standard and Premium need one only for
        # forced tunneling, which this hub doesn't do.
        management_ip_enabled = var.firewall_sku_tier == "Basic"
      }

      firewall_policy = {
        # The policy tier must match the firewall tier.
        sku = var.firewall_sku_tier
      }

      # The module defaults to Standard, which costs more than a small team needs.
      bastion = {
        sku = var.bastion_sku
      }

      virtual_network_gateways = {
        vpn = {
          sku = "VpnGw1AZ"
          # The module defaults to active-active with two public IPs. With P2S,
          # active-active needs a third IP and gives VPN users nothing back, so
          # use active-standby with one IP. The AZ SKU keeps zone redundancy.
          # See docs/adr/0011.
          vpn_active_active_enabled = false
          ip_configurations = {
            default = {}
          }
          # Microsoft Entra ID sign-in needs OpenVPN. The audience is the
          # Microsoft-registered Azure VPN Client, so there's no app to register.
          # See https://learn.microsoft.com/azure/vpn-gateway/point-to-site-entra-gateway
          vpn_point_to_site = var.enable_vpn_point_to_site ? {
            address_space        = [var.vpn_client_address_pool]
            vpn_client_protocols = ["OpenVPN"]
            vpn_auth_types       = ["AAD"]
            aad_tenant           = "https://login.microsoftonline.com/${var.tenant_id}"
            aad_issuer           = "https://sts.windows.net/${var.tenant_id}/"
            aad_audience         = "c632b3df-fb67-4d84-bdcf-b95ad541b5c8"
          } : null
        }

        express_route = {
          # The module has no default SKU for ExpressRoute.
          sku = "ErGw1AZ"
        }
      }

      private_dns_zones = {
        parent_id = module.resource_group["dns"].resource_id
      }
    }
  }
}
