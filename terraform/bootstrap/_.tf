terraform {
  required_version = ">= 0"
  backend "local" {
    path = "../../.facts/terraform/bootstrap.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 7"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2"
    }
  }
}
