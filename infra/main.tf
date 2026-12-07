module "services" {
  source = "./wrapper"
  defaults = {
    runtime = "python3.12"
    memory_size = 128
    timeout = 10
    deployment_config = "CodeDeployDefault.LambdaCanary10Percent5Minutes"
  }
  items = {
    order = { memory_size = 256 }
    payment = { deployment_config = "CodeDeployDefault.LambdaCanary10Percent10Minutes" }
    inventory = { deployment_config = "CodeDeployDefault.LambdaLinear10PercentEvery1Minute" }
  }
}
output "services" { value = module.services.services }
