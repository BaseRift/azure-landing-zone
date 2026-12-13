# Shared ingress: one Application Gateway in the hub publishes web apps from
# the spokes, which stay private behind their private endpoints.
# See docs/adr/0018.

# Application Gateway v2 needs these inbound rules, and no outbound deny rules.
# https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure#network-security-groups
module "application_gateway_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "0.7.0"
  count   = var.enable_application_gateway ? 1 : 0

  name             = local.application_gateway_nsg_name
  location         = var.location
  parent_id        = module.resource_group["hub"].resource_id
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  security_rules = {
    allow_http_from_internet = {
      name                       = "AllowHttpFromInternet"
      description                = "Client traffic to the HTTP listener."
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_address_prefix      = "Internet"
      source_port_range          = "*"
      destination_address_prefix = local.application_gateway_subnet_prefix
      destination_port_range     = "80"
    }
    allow_gateway_manager = {
      name                       = "AllowGatewayManager"
      description                = "Azure manages the gateway's instances on these ports. The gateway fails without it."
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_address_prefix      = "GatewayManager"
      source_port_range          = "*"
      destination_address_prefix = "*"
      destination_port_range     = "65200-65535"
    }
    allow_azure_load_balancer = {
      name                       = "AllowAzureLoadBalancer"
      description                = "Health probes from the Azure load balancer in front of the instances."
      priority                   = 120
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "*"
      source_address_prefix      = "AzureLoadBalancer"
      source_port_range          = "*"
      destination_address_prefix = "*"
      destination_port_range     = "*"
    }
  }
}

# Only with WAF_v2. The AVM module's docs recommend a separate WAF policy over
# the gateway's built-in WAF configuration.
module "application_gateway_waf_policy" {
  source  = "Azure/avm-res-network-applicationgatewaywebapplicationfirewallpolicy/azurerm"
  version = "0.3.0"
  count   = var.enable_application_gateway && local.application_gateway_waf_enabled ? 1 : 0

  name                = local.application_gateway_waf_name
  location            = var.location
  resource_group_name = module.resource_group["hub"].name
  tags                = local.tags
  enable_telemetry    = var.enable_telemetry

  policy_settings = {
    enabled            = true
    mode               = "Prevention"
    request_body_check = true
  }

  managed_rules = {
    managed_rule_set = {
      default = {
        type    = "Microsoft_DefaultRuleSet"
        version = "2.1"
      }
    }
  }
}

# No diagnostic settings here: Deploy-Diag-LogsCat in 30-governance sends the
# gateway's access and health logs to the central workspace. See docs/adr/0007.
module "application_gateway" {
  source  = "Azure/avm-res-network-applicationgateway/azurerm"
  version = "0.6.0"
  count   = var.enable_application_gateway ? 1 : 0

  name             = local.application_gateway_name
  location         = var.location
  parent_id        = module.resource_group["hub"].resource_id
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  sku = {
    name = var.application_gateway_sku
    tier = var.application_gateway_sku
  }

  # With a minimum of 0, an idle gateway pays mostly its fixed price. Three
  # zones, like the hub's zone-redundant VPN gateway.
  autoscale_configuration = {
    min_capacity = 0
    max_capacity = var.application_gateway_max_capacity
  }
  zones = ["1", "2", "3"]

  firewall_policy = local.application_gateway_waf_enabled ? {
    id = module.application_gateway_waf_policy[0].resource_id
  } : null

  # TLS 1.2 or later, for the HTTPS listener that comes with a certificate.
  ssl_policy = {
    policy_type = "Predefined"
    policy_name = "AppGwSslPolicy20220101"
  }

  # The module creates a Standard, static, zone-redundant public IP.
  public_ip_addresses = {
    public = {
      name = local.application_gateway_public_ip
    }
  }

  gateway_ip_configurations = [
    {
      name = "gateway"
      subnet = {
        id = "${module.hub.virtual_network_resource_ids[local.hub_key]}/subnets/${local.application_gateway_subnet_name}"
      }
    },
  ]

  frontend_ip_configurations = [
    {
      name                  = "public"
      public_ip_address_key = "public"
    },
  ]

  frontend_ports = [
    {
      name = "http"
      port = 80
    },
  ]

  backend_address_pools = [
    for key, site in var.application_gateway_sites : {
      name              = key
      backend_addresses = [{ fqdn = site.backend_fqdn }]
    }
  ]

  # HTTPS to the back end, even with an HTTP listener: App Service apps that
  # require HTTPS redirect HTTP to their own host name, which clients can't reach.
  # The host header becomes the app's own name, because App Service picks the
  # app by it. A custom domain on the app would keep the client's host name.
  # https://learn.microsoft.com/azure/application-gateway/configure-web-app
  backend_http_settings_collection = [
    for key, site in var.application_gateway_sites : {
      name                                = key
      protocol                            = "Https"
      port                                = 443
      request_timeout                     = 30
      cookie_based_affinity               = "Disabled"
      pick_host_name_from_backend_address = true
      probe                               = { probe_key = key }
    }
  ]

  probes = [
    for key, site in var.application_gateway_sites : {
      name                                      = key
      protocol                                  = "Https"
      path                                      = site.probe_path
      interval                                  = 30
      timeout                                   = 30
      unhealthy_threshold                       = 3
      pick_host_name_from_backend_http_settings = true
      match = {
        status_codes = ["200-399"]
      }
    }
  ]

  http_listeners = [
    for key, site in var.application_gateway_sites : {
      name                      = key
      protocol                  = "Http"
      frontend_ip_configuration = { frontend_ip_configuration_key = "public" }
      frontend_port             = { frontend_port_key = "http" }
      host_names                = length(site.host_names) > 0 ? site.host_names : null
    }
  ]

  request_routing_rules = [
    for key, site in var.application_gateway_sites : {
      name                  = key
      rule_type             = "Basic"
      priority              = local.application_gateway_rule_priorities[key]
      http_listener         = { http_listener_key = key }
      backend_address_pool  = { backend_address_pool_key = key }
      backend_http_settings = { backend_http_settings_key = key }
    }
  ]

  # The hub module creates the gateway's subnet but doesn't output its ID.
  # Azure rejects a v2 gateway on a subnet whose NSG lacks the GatewayManager
  # rule, so create the rules first and delete them last. The subnet depends
  # only on the NSG itself, not on its rules.
  depends_on = [module.hub, module.application_gateway_nsg]
}
