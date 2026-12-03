terraform {
  required_version = ">= 1.9"
}

locals {
  # CAF doesn't publish region codes, so this map defines them. See docs/adr/0001.
  # Add a region here to make it valid in every layer.
  region_codes = {
    polandcentral      = "plc"
    westeurope         = "weu"
    northeurope        = "neu"
    swedencentral      = "sdc"
    germanywestcentral = "gwc"
    uksouth            = "uks"
  }

  # Resource type part of a name. Layers read it from here, so a mistyped key
  # fails at validate instead of creating a wrongly named resource.
  abbreviations = merge(
    # From CAF's abbreviation recommendations:
    # https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations
    {
      application_gateway     = "agw"
      app_service_plan        = "asp"
      bastion                 = "bas"
      data_collection_rule    = "dcr"
      dns_private_resolver    = "dnspr"
      express_route_gateway   = "ergw"
      firewall                = "afw"
      firewall_policy         = "afwp"
      log_analytics_workspace = "log"
      managed_identity        = "id"
      nat_gateway             = "ng"
      network_interface       = "nic"
      network_security_group  = "nsg"
      os_disk                 = "osdisk"
      private_endpoint        = "pep"
      public_ip               = "pip"
      resource_group          = "rg"
      route                   = "udr"
      route_table             = "rt"
      storage_account         = "st"
      subnet                  = "snet"
      virtual_machine         = "vm"
      virtual_network         = "vnet"
      virtual_network_gateway = "vgw"
      virtual_network_peering = "peer"
      web_app                 = "app"
      waf_policy              = "waf"
    },
    # CAF has no abbreviation for these, so they're this project's choice.
    {
      ddos_protection_plan          = "ddos"
      dns_domain_list               = "dnsdl"
      dns_security_policy           = "dnspol"
      ip_configuration              = "ipconfig"
      private_dns_zone_virtual_link = "vnetlink"
    },
  )

  name_suffix_without_instance = "${var.environment}-${local.region_codes[var.location]}"
  name_suffix                  = "${local.name_suffix_without_instance}-${var.instance}"

  # Platform names that more than one layer needs: the layer that creates the
  # resource and the layers that look it up by name. One copy keeps them in step.
  platform_names = {
    management_resource_group = "${local.abbreviations.resource_group}-management-${local.name_suffix}"
    log_analytics_workspace   = "${local.abbreviations.log_analytics_workspace}-management-${local.name_suffix}"
    hub_resource_group        = "${local.abbreviations.resource_group}-hub-${local.name_suffix}"
    hub_dns_resource_group    = "${local.abbreviations.resource_group}-hub-dns-${local.name_suffix}"

    # 10-management creates these for the Azure Monitor Agent. 30-governance
    # passes them to the VM monitoring policies, and workloads attach the identity.
    vm_data_collection_rule = "${local.abbreviations.data_collection_rule}-vm-${local.name_suffix}"
    ama_managed_identity    = "${local.abbreviations.managed_identity}-ama-${local.name_suffix}"

    # The hub module builds these from 20-connectivity's naming convention,
    # which derives its templates from these values. Spokes look them up.
    hub_virtual_network = "${local.abbreviations.virtual_network}-hub-${local.name_suffix}"
    hub_firewall        = "${local.abbreviations.firewall}-hub-${local.name_suffix}"
    hub_dns_resolver    = "${local.abbreviations.dns_private_resolver}-hub-${local.name_suffix}"
  }

  # Names of a landing zone's spoke network. modules/subscription-vending
  # creates the resources, and workloads look them up. Each subnet gets its own NSG and
  # route table, so those names are keyed by subnet.
  spoke_names = var.landing_zone == null ? null : {
    network_resource_group = "${local.abbreviations.resource_group}-${var.landing_zone}-network-${local.name_suffix}"
    virtual_network        = "${local.abbreviations.virtual_network}-${var.landing_zone}-${local.name_suffix}"
    peering_to_hub         = "${local.abbreviations.virtual_network_peering}-${var.landing_zone}-to-hub-${local.name_suffix}"
    peering_from_hub       = "${local.abbreviations.virtual_network_peering}-hub-to-${var.landing_zone}-${local.name_suffix}"
    dns_link               = "${local.abbreviations.private_dns_zone_virtual_link}-${var.landing_zone}-${local.name_suffix}"
    subnets = {
      for key in var.subnet_keys : key => {
        subnet                 = "${local.abbreviations.subnet}-${var.landing_zone}-${key}-${local.name_suffix}"
        network_security_group = "${local.abbreviations.network_security_group}-${var.landing_zone}-${key}-${local.name_suffix}"
        route_table            = "${local.abbreviations.route_table}-${var.landing_zone}-${key}-${local.name_suffix}"
      }
    }
  }
}
