# Backend local por padrao (gratis). Hom/prod: terraform init -backend-config=envs/<env>-backend.hcl
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      # >= 6.23: integration_target em aws_api_gateway_integration (VPC Link v2 -> ALB)
      version = "~> 6.23"
    }
    random = {
      source = "hashicorp/random"
    }
  }

  backend "local" {
    path = "state/terraform.tfstate"
  }
}
