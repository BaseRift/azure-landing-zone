output "region_code" {
  description = "Three-letter code for the region, for example, `plc`."
  value       = local.region_codes[var.location]
}

output "name_suffix" {
  description = "The `<env>-<region>-<instance>` part of a CAF name, for example, `prod-plc-001`. Put the type and workload in front of it."
  value       = "${var.environment}-${local.region_codes[var.location]}-${var.instance}"
}
