terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.7" }
  }
  backend "s3" {}
}
variable "account_id" { type = string }
provider "aws" {
  region = "ap-southeast-2"
  allowed_account_ids = [var.account_id]
}
