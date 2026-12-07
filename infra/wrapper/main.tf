variable "defaults" { type = any }
variable "items" { type = any }
module "service" {
  for_each = var.items
  source = "../service"
  name = "lab-${each.key}"
  runtime = try(each.value.runtime, var.defaults.runtime)
  memory_size = try(each.value.memory_size, var.defaults.memory_size)
  timeout = try(each.value.timeout, var.defaults.timeout)
  deployment_config = try(each.value.deployment_config, var.defaults.deployment_config)
}
output "services" {
  value = { for k, v in module.service : k => v.release }
}
