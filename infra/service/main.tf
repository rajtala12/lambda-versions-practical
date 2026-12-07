variable "name" { type = string }
variable "runtime" { type = string }
variable "memory_size" { type = number }
variable "timeout" { type = number }
variable "deployment_config" { type = string }
data "archive_file" "initial" {
  type = "zip"
  source_file = "${path.module}/handler.py"
  output_path = "${path.root}/${var.name}.zip"
}
resource "aws_iam_role" "lambda" {
  name = "${var.name}-runtime"
  assume_role_policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Action="sts:AssumeRole",Principal={Service="lambda.amazonaws.com"}}]})
}
resource "aws_cloudwatch_log_group" "lambda" {
  name = "/aws/lambda/${var.name}"
  retention_in_days = 14
}
resource "aws_iam_role_policy" "logs" {
  role = aws_iam_role.lambda.id
  policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Action=["logs:CreateLogStream","logs:PutLogEvents"],Resource="${aws_cloudwatch_log_group.lambda.arn}:*"}]})
}
resource "aws_lambda_function" "this" {
  function_name = var.name
  role = aws_iam_role.lambda.arn
  runtime = var.runtime
  handler = "handler.lambda_handler"
  memory_size = var.memory_size
  timeout = var.timeout
  filename = data.archive_file.initial.output_path
  source_code_hash = data.archive_file.initial.output_base64sha256
  publish = true
  depends_on = [aws_iam_role_policy.logs]
  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}
resource "aws_lambda_alias" "live" {
  name = "live"
  function_name = aws_lambda_function.this.function_name
  function_version = aws_lambda_function.this.version
  lifecycle {
    ignore_changes = [function_version, routing_config]
  }
}
resource "aws_iam_role" "deploy" {
  name = "${var.name}-codedeploy"
  assume_role_policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Action="sts:AssumeRole",Principal={Service="codedeploy.amazonaws.com"}}]})
}
resource "aws_iam_role_policy_attachment" "deploy" {
  role = aws_iam_role.deploy.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRoleForLambda"
}
resource "aws_cloudwatch_metric_alarm" "errors" {
  alarm_name = "${var.name}-live-errors"
  namespace = "AWS/Lambda"
  metric_name = "Errors"
  statistic = "Sum"
  period = 60
  evaluation_periods = 1
  threshold = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data = "notBreaching"
  dimensions = { FunctionName = var.name, Resource = "${var.name}:live" }
}
resource "aws_codedeploy_app" "this" {
  name = var.name
  compute_platform = "Lambda"
}
resource "aws_codedeploy_deployment_group" "this" {
  app_name = aws_codedeploy_app.this.name
  deployment_group_name = "live"
  service_role_arn = aws_iam_role.deploy.arn
  deployment_config_name = var.deployment_config
  deployment_style {
    deployment_type = "BLUE_GREEN"
    deployment_option = "WITH_TRAFFIC_CONTROL"
  }
  alarm_configuration {
    enabled = true
    alarms = [aws_cloudwatch_metric_alarm.errors.alarm_name]
    ignore_poll_alarm_failure = false
  }
  auto_rollback_configuration {
    enabled = true
    events = ["DEPLOYMENT_FAILURE","DEPLOYMENT_STOP_ON_ALARM","DEPLOYMENT_STOP_ON_REQUEST"]
  }
  depends_on = [aws_iam_role_policy_attachment.deploy, aws_lambda_alias.live]
}
output "release" {
  value = { function_name = var.name, alias = aws_lambda_alias.live.name, app = aws_codedeploy_app.this.name, group = aws_codedeploy_deployment_group.this.deployment_group_name }
}
